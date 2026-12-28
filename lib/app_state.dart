import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'android.dart';
import 'downloader.dart';

enum Status { waiting, running, done, failed, cancelled }

class Item {
  Item(this.url, this.choice,
      [this.section, this.extras = const {}, this.tune = const Tune()]);

  final String url;
  final Choice choice;
  final Section? section;
  final Set<Extra> extras;
  final Tune tune;
  Status status = Status.waiting;
  double? progress;
  String? path;
  String? error;
  String? thumbnail;
  String? title;
}

/// Cola, historial y ajustes. Avisa a las pantallas cuando algo cambia.
class AppState extends ChangeNotifier {
  AppState({Downloader? downloader, this.file})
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

  final queue = <Item>[];
  final history = <String>[];

  /// Miniatura de cada archivo del historial.
  final thumbnails = <String, String>{};
  String outputDir = defaultOutputDir();
  Choice choice = Choice.p1080;
  bool dark = true;

  /// Lo marcado en los cajones.
  final extras = <Extra>{};
  Tune tune = const Tune();
  bool _working = false;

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
    queue.addAll(urls.map((url) => Item(url, choice, section, {...extras}, tune)));
    notifyListeners();
    _work();
    return urls.length;
  }

  /// Descarga de uno en uno mientras haya enlaces esperando.
  Future<void> _work() async {
    if (_working) return;
    _working = true;
    while (true) {
      final item =
          queue.where((item) => item.status == Status.waiting).firstOrNull;
      if (item == null) break;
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
        item.status = Status.failed;
      } on PlatformException catch (e) {
        item.error = e.message ?? e.code;
        item.status = Status.failed;
      } on IOException catch (e) {
        item.error = '$e';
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
      ..status = Status.waiting
      ..progress = null
      ..error = null;
    notifyListeners();
    _work();
  }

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
    this.tune = tune;
    _save();
    notifyListeners();
  }

  void update({String? outputDir, Choice? choice, bool? dark}) {
    final folder = outputDir?.trim();
    if (folder != null && folder.isNotEmpty) this.outputDir = folder;
    this.choice = choice ?? this.choice;
    this.dark = dark ?? this.dark;
    _save();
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
      choice = Choice.values.byName(data['choice'] as String);
      dark = data['board'] as bool? ?? true;
      tune = Tune.fromJson(
          (data['tune'] as Map?)?.cast<String, dynamic>() ?? const {});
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
      file.writeAsStringSync(jsonEncode({
        'history': history,
        'thumbnails': thumbnails,
        'outputDir': outputDir,
        // "Fotos" es de cada enlace, no la calidad de siempre.
        'choice': (choice == Choice.photos ? Choice.p1080 : choice).name,
        'board': dark,
        'extras': [for (final extra in extras) extra.name],
        'tune': tune.toJson(),
      }));
    } on IOException catch (e) {
      debugPrint('No se pudieron guardar los datos: $e');
    }
  }
}
