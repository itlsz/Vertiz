import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'android.dart';
import 'downloader.dart';
import 'engine.dart';
import 'notice.dart';
import 'sources.dart';
import 'self_update.dart';
import 'update.dart';

enum Status { waiting, running, done, failed, cancelled }

class Item {
  Item(this.url, this.choice,
      [this.section, this.extras = const {}, this.tune = const Tune()]);

  final String url;
  final Choice choice;
  final Section? section;
  final Set<Extra> extras;

  /// Cambia al reintentar, para que valga lo que se acaba de ajustar.
  Tune tune;
  Status status = Status.waiting;

  /// Lo que la cancela mientras corre.
  Job? job;
  double? progress;
  String? path;
  String? error;

  /// Si falló por falta de sesión: la cola ofrece elegirla ahí mismo.
  bool needsSession = false;
  String? thumbnail;
  String? title;
}

/// Cola, historial y ajustes. Avisa a las pantallas cuando algo cambia.
class AppState extends ChangeNotifier {
  AppState({Downloader? downloader, this.file, this.notice = showNotice})
      : downloader = downloader ?? Downloader() {
    _load();
    if (Platform.isAndroid) {
      Android.onCancel = () {
        _with(Status.running).forEach(remove);
      };
    }
  }

  String? _shown;

  /// En Android, el boleto de la notificación sigue a lo que se descarga.
  void _notify() {
    if (!Platform.isAndroid) return;
    final running = _with(Status.running);
    if (running.isEmpty) return;
    final value = progress;
    final percent = value == null ? -1 : (value * 100).round();
    final waiting = _with(Status.waiting).length;
    final title = running.length == 1
        ? running.single.title ?? running.single.url
        : '${running.length} descargas';
    // Solo cuando cambia algo: Android descarta los avisos muy seguidos.
    final key = '$title|$percent|$waiting';
    if (key == _shown) return;
    _shown = key;
    Android.progress(title, percent, waiting);
  }

  /// El avance de todo lo que se descarga ahora, o null si aún no se sabe.
  double? get progress {
    final known =
        _with(Status.running).map((item) => item.progress).nonNulls.toList();
    return known.isEmpty
        ? null
        : known.reduce((a, b) => a + b) / _with(Status.running).length;
  }

  final Downloader downloader;

  /// Dónde se guardan historial y ajustes; null no guarda nada.
  final File? file;

  /// Avisa fuera de la app; en Android ya lo hace su notificación.
  final Future<void> Function(String title, String body) notice;

  final queue = <Item>[];
  final history = <String>[];

  /// Miniatura de cada archivo del historial.
  final thumbnails = <String, String>{};
  String outputDir = defaultOutputDir();

  /// La calidad y el formato de siempre, y con cuál de los dos se empieza.
  Choice video = Choice.p1080;
  Choice audio = Choice.mp3;
  bool _audioFirst = false;
  Choice get usual => _audioFirst ? audio : video;

  /// Lo elegido para el enlace actual: puede no ser lo de siempre.
  late Choice choice = usual;
  bool dark = true;

  /// Lo marcado en los cajones.
  final extras = <Extra>{};
  Tune tune = const Tune();

  /// La sesión elegida para Instagram. No se usa en ningún otro sitio.
  Tune _instagram = const Tune();
  Tune get instagram => _instagram;

  /// La última versión publicada que se conoce y cuándo se consultó.
  String? _latest;
  DateTime? _checked;
  /// Cuántas descargas van a la vez.
  int parallel = 2;

  /// Lo que ya acabó de la tanda en curso, para avisar una sola vez.
  final _finished = <Item>[];

  /// Mientras se actualiza el motor, la cola espera.
  bool _updating = false;
  bool get updating => _updating;

  /// La versión nueva que se puede instalar, o null si esta es la última.
  String? get newVersion {
    final latest = _latest;
    return latest != null && isNewer(latest) ? latest : null;
  }

  /// Los programas del motor que tienen una versión nueva.
  List<String> engineUpdates = const [];

  /// Lo que falta del motor, y lo que se está instalando ahora.
  List<String> missing = const [];
  String? installing;

  /// Si antes hay que bajar WinGet o Homebrew.
  bool needsInstaller = false;

  /// Sin el de fotos se puede descargar todo lo demás.
  bool get engineReady => !missing
      .any((name) => name != 'gallery-dl' || choice == Choice.photos);

  /// Mira si el motor está completo. Se repite al volver a la app, por si se
  /// instaló por fuera.
  void checkEngine({List<String> Function() find = missingPrograms}) {
    if (_updating) return;
    missing = find();
    needsInstaller = false;
    notifyListeners();
  }

  /// Instala lo que falta. Devuelve qué salió mal, o null si quedó completo.
  Future<String?> installEngine({
    Future<bool> Function() ready = hasInstaller,
    Future<void> Function(String) install = installProgram,
    List<String> Function() find = missingPrograms,
  }) async {
    if (_updating) return null;
    _updating = true;
    notifyListeners();
    try {
      needsInstaller = !await ready();
      if (needsInstaller) {
        return 'Vertiz instala el motor con $installer. Bájalo, instálalo y '
            'vuelve aquí.';
      }
      for (final name in missing) {
        installing = name;
        notifyListeners();
        await install(name);
      }
      missing = find();
      return missing.isEmpty
          ? null
          : 'No se pudo instalar: ${missing.join(', ')}. Revisa tu internet y '
              'reintenta.';
    } finally {
      installing = null;
      _updating = false;
      _work();
    }
  }

  bool get hasNews => newVersion != null || engineUpdates.isNotEmpty;

  /// Pregunta si hay versiones nuevas, como mucho una vez al día.
  Future<void> checkUpdates({
    Future<String?> Function() app = fetchLatest,
    Future<List<String>?> Function() engine = outdatedPrograms,
    DateTime? now,
  }) async {
    final today = now ?? DateTime.now();
    final last = _checked;
    if (last != null && today.difference(last).abs().inHours < 24) return;
    final (latest, outdated) = await (app(), engine()).wait;
    _latest = latest ?? _latest;
    engineUpdates = outdated ?? engineUpdates;
    // Si algo no se pudo saber, se vuelve a intentar la próxima vez.
    if (latest != null && outdated != null) _checked = today;
    _save();
    notifyListeners();
  }

  /// Cuánto lleva la descarga de la versión nueva; null si no se está bajando.
  double? appProgress;

  /// Actualiza Vertiz. Devuelve qué salió mal, o null si ya se entregó.
  Future<String?> updateApp({
    Future<void> Function(void Function(double)) install = installUpdate,
  }) async {
    if (_with(Status.running).isNotEmpty) {
      return 'Actualiza cuando terminen las descargas en curso.';
    }
    if (_updating) return 'Ya se está actualizando.';
    _updating = true;
    appProgress = 0;
    notifyListeners();
    try {
      await install((value) {
        appProgress = value;
        notifyListeners();
      });
      return null;
    } on UpdateException catch (e) {
      return e.message;
    } finally {
      appProgress = null;
      _updating = false;
      _work();
    }
  }

  /// Pone al día el motor y devuelve cómo fue, para mostrarlo.
  Future<String> updateEngine({
    Future<List<String>?> Function() check = outdatedPrograms,
    Future<bool> Function(List<String>) update = updatePrograms,
  }) async {
    if (_with(Status.running).isNotEmpty) {
      return 'Actualiza cuando terminen las descargas en curso.';
    }
    if (_updating) return 'Ya se está actualizando.';
    _updating = true;
    notifyListeners();
    final List<String>? outdated;
    final bool done;
    try {
      outdated = await check();
      if (outdated == null) return 'No se pudieron buscar actualizaciones. Revisa tu internet.';
      done = outdated.isEmpty || await update(outdated);
      engineUpdates = done ? const [] : outdated;
      _save();
    } finally {
      _updating = false;
      _work();
    }
    if (outdated.isEmpty) return 'El motor está al día.';
    final names = outdated.join(', ');
    return done ? 'Actualizado: $names.' : 'No se pudo actualizar: $names.';
  }

  /// Para Instagram manda la sesión que se eligió para él; si no hay, la
  /// general.
  Tune tuneFor(String url) => _instagram.hasSession && isInstagram(url)
      ? tune.withSession(
          cookies: _instagram.cookies, cookieFile: _instagram.cookieFile)
      : tune;

  static File defaultFile() {
    if (Platform.isAndroid) return File('${Android.files}/datos.json');
    final env = Platform.environment;
    final base = Platform.isWindows
        ? env['APPDATA']
        : '${env['HOME']}/Library/Application Support';
    return File(
        [base, 'Vertiz', 'datos.json'].join(Platform.pathSeparator));
  }

  /// Pone en la cola los enlaces de [text] y devuelve cuántos encontró.
  int add(String text, {Section? section}) {
    final urls = extractUrls(text);
    queue.addAll(urls.map(
        (url) => Item(url, choice, section, {...extras}, tuneFor(url))));
    _work();
    return urls.length;
  }

  List<Item> _with(Status status) =>
      queue.where((item) => item.status == status).toList();

  /// Pone en marcha lo que espera, hasta [parallel] descargas a la vez.
  void _work() {
    if (_updating) return;
    final running = _with(Status.running);
    for (final item in _with(Status.waiting)) {
      if (running.length >= parallel) break;
      // El mismo enlace dos veces a la vez escribiría en el mismo archivo.
      if (running.any((other) => other.url == item.url)) continue;
      running.add(item);
      _download(item);
    }
    _notify();
    notifyListeners();
    if (running.isNotEmpty || _finished.isEmpty) return;
    final finished = [..._finished];
    _finished.clear();
    _announce(finished);
  }

  Future<void> _download(Item item) async {
    final job = item.job = Job();
    item.status = Status.running;
    try {
      final path = await downloader.download(item.url, item.choice, outputDir,
          (value) {
        item.progress = value;
        _notify();
        notifyListeners();
      },
          job: job,
          section: item.section,
          extras: item.extras,
          tune: item.tune,
          onThumbnail: (url) => item.thumbnail = url,
          onTitle: (title) {
            item.title = title;
            _notify();
            notifyListeners();
          });
      item.path = path;
      item.status = path == null ? Status.cancelled : Status.done;
      if (path != null) {
        history
          ..remove(path)
          ..insert(0, path);
        final thumbnail = item.thumbnail;
        if (thumbnail != null) thumbnails[path] = thumbnail;
        _save();
      }
    } on DownloadException catch (e) {
      item.error = e.message;
      item.needsSession = e.needsSession;
      item.status = Status.failed;
    } on PlatformException catch (e) {
      item.error = e.message ?? e.code;
      item.status = Status.failed;
    } on IOException catch (e) {
      item.error = '$e';
      item.status = Status.failed;
    } catch (e, stack) {
      // Un fallo imprevisto no debe dejar trabada la cola.
      debugPrint('$e\n$stack');
      item.error = 'Ocurrió un error inesperado: $e';
      item.status = Status.failed;
    }
    _finished.add(item);
    _work();
  }

  /// Avisa de cómo quedó la tanda; lo cancelado no se cuenta.
  Future<void> _announce(List<Item> finished) async {
    int count(Status status) =>
        finished.where((item) => item.status == status).length;
    final done = count(Status.done), failed = count(Status.failed);
    final (title, body) = switch (done + failed) {
      0 => (null, null),
      1 => (
          done == 0 ? 'No se pudo descargar' : 'Descarga lista',
          finished
              .where((item) => item.status != Status.cancelled)
              .map((item) => item.title ?? item.url)
              .single
        ),
      _ => (
          'Descargas terminadas',
          failed == 0 ? 'Listas: $done' : 'Listas: $done. Con error: $failed.'
        ),
    };
    if (Platform.isAndroid) {
      _shown = null;
      return Android.finish(title: body, failed: done == 0);
    }
    if (title != null && body != null) await notice(title, body);
  }

  /// Cancela la descarga en curso, o quita de la lista cualquier otra.
  void remove(Item item) {
    if (item.status == Status.running) {
      item.job?.cancel();
    } else {
      queue.remove(item);
    }
    notifyListeners();
  }

  void retry(Item item) {
    item
      ..tune = tuneFor(item.url)
      ..status = Status.waiting
      ..progress = null
      ..needsSession = false
      ..error = null;
    _work();
  }

  /// Guarda dónde está abierta la cuenta de Instagram; sin nada, la olvida.
  void useInstagram({String cookies = '', String cookieFile = ''}) {
    _instagram =
        const Tune().withSession(cookies: cookies, cookieFile: cookieFile);
    _save();
    notifyListeners();
  }

  /// Guarda la sesión para el sitio de [url]: Instagram tiene la suya.
  void useSession(String url, {String cookies = '', String cookieFile = ''}) =>
      isInstagram(url)
          ? useInstagram(cookies: cookies, cookieFile: cookieFile)
          : adjust(tune.withSession(cookies: cookies, cookieFile: cookieFile));

  void clearHistory() {
    history.clear();
    thumbnails.clear();
    _save();
    notifyListeners();
  }

  void runTogether(int count) {
    parallel = count;
    _save();
    _work();
  }

  void toggle(Extra extra) {
    if (!extras.remove(extra)) extras.add(extra);
    _save();
    notifyListeners();
  }

  void adjust(Tune tune) {
    // Quien cambia la sesión en el cajón Red quiere esa en todos los sitios.
    if (tune.cookies != this.tune.cookies ||
        tune.cookieFile != this.tune.cookieFile) {
      _instagram = const Tune();
    }
    this.tune = tune;
    _save();
    notifyListeners();
  }

  void update({String? outputDir, bool? dark}) {
    this.outputDir = outputDir ?? this.outputDir;
    this.dark = dark ?? this.dark;
    _save();
    notifyListeners();
  }

  /// Guarda [value] como la calidad o el formato de siempre.
  void prefer(Choice value) {
    value.isAudio ? audio = value : video = value;
    if (choice != Choice.photos && choice.isAudio == value.isAudio) {
      choice = value;
    }
    _save();
    notifyListeners();
  }

  /// Lo que se elige a mano. "Fotos" es de cada enlace y no se guarda.
  void choose(Choice value) {
    choice = value;
    if (value == Choice.photos) return notifyListeners();
    _audioFirst = value.isAudio;
    prefer(value);
  }

  /// Lo que pide un enlace concreto, sin cambiar lo de siempre.
  void adapt(Choice value) {
    choice = value;
    notifyListeners();
  }

  void _load() {
    final file = this.file;
    if (file == null || !file.existsSync()) return;
    try {
      final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      history.addAll((data['history'] as List).cast<String>());
      thumbnails.addAll(
          (data['thumbnails'] as Map?)?.cast<String, String>() ?? const {});
      outputDir = data['outputDir'] as String;
      video = Choice.values.byName(data['video'] as String? ?? video.name);
      audio = Choice.values.byName(data['audio'] as String? ?? audio.name);
      // Hasta la 0.3.0 solo se guardaba esta.
      final last = Choice.values.byName(data['choice'] as String);
      _audioFirst = last.isAudio;
      last.isAudio ? audio = last : video = last;
      dark = data['board'] as bool? ?? true;
      parallel = data['parallel'] as int? ?? parallel;
      tune = Tune.fromJson(
          (data['tune'] as Map?)?.cast<String, dynamic>() ?? const {});
      _instagram = Tune.fromJson(
          (data['instagram'] as Map?)?.cast<String, dynamic>() ?? const {});
      _latest = data['latest'] as String?;
      engineUpdates = (data['engine'] as List?)?.cast<String>() ?? const [];
      _checked = DateTime.tryParse(data['checked'] as String? ?? '');
      extras.addAll(((data['extras'] as List?) ?? const [])
          .map((name) => Extra.values.byName(name as String)));
    } catch (e) {
      // Un archivo dañado no debe impedir que la app abra.
      debugPrint('No se pudieron leer los datos: $e');
    }
  }

  void _save() {
    final file = this.file;
    if (file == null) return;
    try {
      file.parent.createSync(recursive: true);
      // Primero aparte: si algo se corta a medias, queda lo anterior.
      final draft = File('${file.path}.tmp');
      draft.writeAsStringSync(jsonEncode({
        'history': history,
        'thumbnails': thumbnails,
        'outputDir': outputDir,
        'choice': usual.name,
        'video': video.name,
        'audio': audio.name,
        'board': dark,
        'parallel': parallel,
        'extras': [for (final extra in extras) extra.name],
        'tune': tune.toJson(),
        'instagram': _instagram.toJson(),
        'latest': _latest,
        'engine': engineUpdates,
        'checked': _checked?.toIso8601String(),
      }));
      draft.renameSync(file.path);
    } on IOException catch (e) {
      debugPrint('No se pudieron guardar los datos: $e');
    }
  }
}
