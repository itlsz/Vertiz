import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Lo que se puede pedir: calidad de video o formato de audio.
enum Choice {
  best('Mejor disponible'),
  p1080('1080p'),
  p720('720p'),
  p480('480p'),
  mp3('MP3'),
  m4a('M4A');

  const Choice(this.label);
  final String label;
  bool get isAudio => this == mp3 || this == m4a;
}

const _progressTag = 'VZP|';
const _fileTag = 'VZF|';

/// Todos los enlaces http(s) que haya en [text], sin repetir.
List<String> extractUrls(String text) =>
    RegExp(r'https?://[^\s<>"]+', caseSensitive: false)
        .allMatches(text)
        .map((match) => match[0]!)
        .toSet()
        .toList();

String defaultOutputDir() {
  final home =
      Platform.environment[Platform.isWindows ? 'USERPROFILE' : 'HOME'];
  return [home, 'Downloads', 'Vertiz'].join(Platform.pathSeparator);
}

List<String> buildArgs({
  required String url,
  required Choice choice,
  required String outputDir,
  String? ffmpegDir,
}) {
  // "res" prefiere la mayor resolución que no pase del límite.
  final limit = switch (choice) {
    Choice.p1080 => 'res:1080,',
    Choice.p720 => 'res:720,',
    Choice.p480 => 'res:480,',
    _ => 'res,',
  };
  return [
    '--ignore-config',
    '--no-playlist',
    '--no-mtime',
    '--windows-filenames',
    '--newline',
    '--progress',
    '--encoding', 'utf-8',
    '--progress-template', 'download:$_progressTag%(progress._percent_str)s',
    '--print', 'after_move:$_fileTag%(filepath)s',
    '-P', outputDir,
    // La calidad va en el nombre para no confundir dos descargas del mismo video.
    '-o', '%(title).80B [%(id)s] ${choice.name}.%(ext)s',
    if (ffmpegDir != null) ...['--ffmpeg-location', ffmpegDir],
    if (choice.isAudio) ...[
      '-x',
      '--audio-format', choice.name,
      '--audio-quality', '0',
      '--embed-metadata',
    ] else ...[
      '-f', 'bv*+ba/b',
      '-S', '${limit}vcodec:h264,acodec:aac',
      '--merge-output-format', 'mp4',
    ],
    // Todo lo que siga a "--" es un enlace, nunca una opción.
    '--',
    url,
  ];
}

/// Avance de 0 a 1 si [line] es una línea de progreso.
double? parseProgress(String line) {
  if (!line.startsWith(_progressTag)) return null;
  final value = double.tryParse(
      line.substring(_progressTag.length).replaceAll('%', '').trim());
  return value == null ? null : (value / 100).clamp(0, 1).toDouble();
}

/// Ruta del archivo terminado si [line] la anuncia.
String? parseFile(String line) => line.startsWith(_fileTag)
    ? line.substring(_fileTag.length).trim()
    : null;

/// Carpetas donde buscar yt-dlp y ffmpeg.
List<String> toolFolders() {
  final env = Platform.environment;
  final local = env['LOCALAPPDATA'];
  final windows = Platform.isWindows;
  return [
    File(Platform.resolvedExecutable).parent.path,
    ...(env['PATH'] ?? env['Path'] ?? '').split(windows ? ';' : ':'),
    if (windows && local != null) '$local\\Microsoft\\WinGet\\Links',
    // Las apps de Mac abiertas desde Finder no reciben el PATH de Homebrew.
    if (!windows) ...['/opt/homebrew/bin', '/usr/local/bin'],
  ].where((folder) => folder.isNotEmpty).toList();
}

String? findTool(String name) {
  final file = Platform.isWindows ? '$name.exe' : name;
  for (final folder in toolFolders()) {
    final candidate = File('$folder${Platform.pathSeparator}$file');
    if (candidate.existsSync()) return candidate.path;
  }
  return null;
}

class DownloadException implements Exception {
  DownloadException(this.message);
  final String message;
  @override
  String toString() => message;
}

class Downloader {
  Process? _process;
  bool _cancelled = false;


  /// Descarga [url] y devuelve la ruta del archivo, o null si se canceló.
  Future<String?> download(
    String url,
    Choice choice,
    String outputDir,
    void Function(double) onProgress,
  ) async {
    _cancelled = false;
    if (!Platform.isWindows && !Platform.isMacOS) {
      throw DownloadException(
          'Las descargas todavía no funcionan en este sistema.');
    }
    final ytDlp = findTool('yt-dlp');
    final ffmpeg = findTool('ffmpeg');
    if (ytDlp == null || ffmpeg == null) {
      throw DownloadException(
          'Falta ${ytDlp == null ? 'yt-dlp' : 'ffmpeg'}. Instálalo y abre Vertiz de nuevo.');
    }
    Directory(outputDir).createSync(recursive: true);

    final process = await Process.start(
      ytDlp,
      buildArgs(
        url: url,
        choice: choice,
        outputDir: outputDir,
        ffmpegDir: File(ffmpeg).parent.path,
      ),
      // yt-dlp también necesita encontrar a Deno.
      environment: {
        'PATH': toolFolders().join(Platform.isWindows ? ';' : ':'),
      },
    );
    _process = process;
    if (_cancelled) cancel();

    String? path;
    var error = '';
    Stream<String> lines(Stream<List<int>> stream) => stream
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter());

    final out = lines(process.stdout).forEach((line) {
      final progress = parseProgress(line);
      if (progress != null) onProgress(progress);
      path = parseFile(line) ?? path;
    });
    final err = lines(process.stderr).forEach((line) {
      if (line.startsWith('ERROR:')) error = line.substring(6).trim();
    });
    final code = await process.exitCode;
    await Future.wait([out, err]);
    _process = null;

    if (_cancelled) return null;
    if (code != 0 || path == null) {
      throw DownloadException(
          error.isEmpty ? 'No se pudo descargar (código $code).' : error);
    }
    return path;
  }

  void cancel() {
    _cancelled = true;
    final process = _process;
    if (process == null) return;
    // También hay que terminar a ffmpeg y demás procesos hijos.
    if (Platform.isWindows) {
      Process.run('taskkill', ['/T', '/F', '/PID', '${process.pid}']);
    } else {
      Process.run('pkill', ['-P', '${process.pid}'])
          .whenComplete(process.kill);
    }
  }
}
