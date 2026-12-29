import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'android.dart';
import 'downloader.dart';
import 'engine.dart';
import 'notice.dart';
import 'sources.dart';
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
        final running =
            queue.where((item) => item.status == Status.running).firstOrNull;
        if (running != null) remove(running);
      };
    }
  }

  String? _shown;

  /// En Android, el boleto de la notificación sigue a la descarga en curso.
  void _notify(Item item) {
    if (!Platform.isAndroid) return;
    final value = item.progress;
    final percent = value == null ? -1 : (value * 100).round();
    final waiting =
        queue.where((other) => other.status == Status.waiting).length;
    final title = item.title ?? item.url;
    // Solo cuando cambia algo: Android descarta los avisos muy seguidos.
    final key = '$title|$percent|$waiting';
    if (key == _shown) return;
    _shown = key;
    Android.progress(title, percent, waiting);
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
  bool _working = false;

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
      notifyListeners();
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

  /// Pone al día el motor y devuelve cómo fue, para mostrarlo.
  Future<String> updateEngine({
    Future<List<String>?> Function() check = outdatedPrograms,
    Future<bool> Function(List<String>) update = updatePrograms,
  }) async {
    if (_working) return 'Actualiza cuando termine la descarga en curso.';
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
      notifyListeners();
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
    notifyListeners();
    _work();
    return urls.length;
  }

  /// Descarga de uno en uno mientras haya enlaces esperando.
  Future<void> _work() async {
    if (_working || _updating) return;
    _working = true;
    final finished = <Item>[];
    while (true) {
      final item =
          queue.where((item) => item.status == Status.waiting).firstOrNull;
      if (item == null) break;
      finished.add(item);
      item.status = Status.running;
      _notify(item);
      notifyListeners();
      try {
        final path = await downloader
            .download(item.url, item.choice, outputDir, (value) {
          item.progress = value;
          _notify(item);
          notifyListeners();
        },
            section: item.section,
            extras: item.extras,
            tune: item.tune,
            onThumbnail: (url) => item.thumbnail = url,
            onTitle: (title) {
              item.title = title;
              _notify(item);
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
      notifyListeners();
      if (Platform.isAndroid &&
          !queue.any((other) => other.status == Status.waiting)) {
        _shown = null;
        await Android.finish(
          title: item.status == Status.cancelled
              ? null
              : item.title ?? item.url,
          failed: item.status == Status.failed,
        );
      }
    }
    _working = false;
    if (!Platform.isAndroid) await _announce(finished);
  }

  /// Avisa de cómo quedaron las descargas; lo cancelado no se cuenta.
  Future<void> _announce(List<Item> finished) async {
    final done =
        finished.where((item) => item.status == Status.done).toList();
    final failed =
        finished.where((item) => item.status == Status.failed).toList();
    final all = [...done, ...failed];
    if (all.isEmpty) return;
    if (all.length == 1) {
      final item = all.single;
      return notice(done.isEmpty ? 'No se pudo descargar' : 'Descarga lista',
          item.title ?? item.url);
    }
    await notice(
      'Descargas terminadas',
      failed.isEmpty
          ? 'Listas: ${done.length}'
          : 'Listas: ${done.length}. Con error: ${failed.length}.',
    );
  }

  /// Cancela la descarga en curso, o quita de la lista cualquier otra.
  void remove(Item item) {
    if (item.status == Status.running) {
      downloader.cancel();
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
    notifyListeners();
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
