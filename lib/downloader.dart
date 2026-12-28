import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Lo que se puede pedir: calidad de video o formato de audio.
enum Choice {
  best('Mejor disponible'),
  p2160('4K', 2160),
  p1440('2K', 1440),
  p1080('1080p', 1080),
  p720('720p', 720),
  p480('480p', 480),
  p360('360p', 360),
  p240('240p', 240),
  p144('144p', 144),
  mp3('MP3'),
  m4a('M4A'),
  flac('FLAC'),
  opus('Opus'),
  wav('WAV');

  const Choice(this.label, [this.height]);
  final String label;
  final int? height;
  bool get isAudio => height == null && this != best;
}

/// Lo que se puede añadir a una descarga.
enum Extra {
  subtitles('Subtítulos'),
  autoSubs('También automáticos'),
  embedSubs('Dentro del video'),
  cover('Carátula'),
  chapters('Capítulos'),
  splitChapters('Separar por capítulos'),
  sponsor('Quitar patrocinios'),
  thumbnail('Guardar miniatura'),
  mkv('Archivo MKV'),
  bitrate320('MP3 a 320 kbps');

  const Extra(this.label);
  final String label;

  /// Si tiene sentido con lo elegido: sin subtítulos en audio, por ejemplo.
  bool appliesTo(Choice choice) => switch (this) {
        subtitles || autoSubs || embedSubs || mkv => !choice.isAudio,
        bitrate320 => choice == Choice.mp3,
        // WAV no admite imagen dentro.
        cover => choice != Choice.wav,
        _ => true,
      };
}

/// Un tramo del video, en segundos.
class Section {
  const Section(this.start, this.end);
  final int start;
  final int? end;
}

/// Lee "90", "1:30" o "1:02:03" como segundos. Null si no se entiende.
int? parseTime(String text) {
  final match = RegExp(r'^(?:(?:(\d+):)?(\d{1,2}):)?(\d+)$')
      .firstMatch(text.trim());
  if (match == null) return null;
  int part(int i) => int.parse(match[i] ?? '0');
  return part(1) * 3600 + part(2) * 60 + part(3);
}

String formatTime(int seconds) {
  String two(int n) => '$n'.padLeft(2, '0');
  final h = seconds ~/ 3600, m = seconds ~/ 60 % 60, s = seconds % 60;
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}';
}

class Entry {
  const Entry(this.url, this.title);
  final String url;
  final String title;
}

/// Datos de un enlace antes de descargarlo: un video o una lista.
class MediaInfo {
  const MediaInfo({
    required this.title,
    this.uploader,
    this.duration,
    this.thumbnail,
    this.heights = const {},
    this.entries = const [],
  });

  final String title;
  final String? uploader;
  final int? duration;
  final String? thumbnail;

  /// Resolución (el lado más corto, para que sirvan los videos verticales)
  /// y peso aproximado en bytes (null si no se sabe).
  final Map<int, int?> heights;

  /// Videos de una lista; vacío si es un solo video.
  final List<Entry> entries;

  /// Si el video tiene la calidad de [choice].
  bool offers(Choice choice) =>
      choice.height == null || heights.isEmpty || _match(choice) != null;

  int? sizeFor(Choice choice) => heights[_match(choice)];

  /// La mayor resolución disponible que cae en el escalón de [choice]:
  /// por encima del escalón anterior y sin pasar del suyo. Así un video
  /// ancho de 1920x800 cuenta como 2K, que es como lo pedirá yt-dlp.
  int? _match(Choice choice) {
    final top = choice.height;
    if (top == null) return null;
    final below = Choice.values
        .map((c) => c.height ?? 0)
        .where((h) => h < top)
        .fold(0, (a, b) => a > b ? a : b);
    final found = heights.keys.where((h) => h > below && h <= top).toList()
      ..sort();
    return found.lastOrNull;
  }
}

MediaInfo parseInfo(Map<String, dynamic> json) {
  final entries = [
    for (final entry in (json['entries'] as List?) ?? const [])
      if (entry is Map && '${entry['url']}'.startsWith('http'))
        Entry('${entry['url']}', '${entry['title'] ?? entry['url']}'),
  ];
  final formats = ((json['formats'] as List?) ?? const []).whereType<Map>();
  int? size(Map format) =>
      ((format['filesize'] ?? format['filesize_approx']) as num?)?.round();
  // El mejor audio se suma al video que no lo trae incluido.
  final audio = formats
      .where((f) => f['vcodec'] == 'none')
      .map((f) => size(f) ?? 0)
      .fold(0, (a, b) => a > b ? a : b);
  final heights = <int, int?>{};
  for (final format in formats) {
    var height = format['height'];
    final width = format['width'];
    if (height is int && width is int && width < height) height = width;
    if (height is! int || format['vcodec'] == 'none') continue;
    final bytes = size(format);
    final total = bytes == null
        ? null
        : bytes + (format['acodec'] == 'none' ? audio : 0);
    final known = heights[height];
    heights[height] =
        total != null && (known == null || total > known) ? total : known;
  }
  return MediaInfo(
    title: '${json['title'] ?? 'Sin título'}',
    uploader: json['uploader'] as String?,
    duration: (json['duration'] as num?)?.round(),
    thumbnail: json['thumbnail'] as String?,
    heights: heights,
    entries: entries,
  );
}

const _progressTag = 'VZP|';
const _fileTag = 'VZF|';
const _thumbTag = 'VZT|';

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
  Section? section,
  Set<Extra> extras = const {},
}) {
  final wanted = extras.where((extra) => extra.appliesTo(choice)).toSet();
  bool has(Extra extra) => wanted.contains(extra);
  final subtitles =
      has(Extra.subtitles) || has(Extra.autoSubs) || has(Extra.embedSubs);
  // Cambian el contenido del archivo, así que también su nombre.
  final mark = [
    if (has(Extra.bitrate320)) ' 320',
    if (has(Extra.sponsor)) ' sin patrocinios',
  ].join();
  // "res" prefiere la mayor resolución que no pase del límite.
  final limit = choice.height == null ? 'res,' : 'res:${choice.height},';
  final range = section == null
      ? null
      : '*${section.start}-${section.end ?? 'inf'}';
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
    '--print', 'before_dl:$_thumbTag%(thumbnail)s',
    '-P', outputDir,
    // La calidad va en el nombre para no confundir dos descargas del mismo video.
    '-o',
    '%(title).80B [%(id)s] ${choice.name}${section == null ? '' : ' ${section.start}-${section.end ?? 'fin'}'}$mark.%(ext)s',
    // Recorta en el segundo exacto, aunque tarda más.
    if (range != null) ...[
      '--download-sections', range,
      '--force-keyframes-at-cuts',
    ],
    if (ffmpegDir != null) ...['--ffmpeg-location', ffmpegDir],
    if (choice.isAudio) ...[
      '-x',
      '--audio-format', choice.name,
      '--audio-quality', has(Extra.bitrate320) ? '320K' : '0',
      '--embed-metadata',
    ] else ...[
      '-f', 'bv*+ba/b',
      '-S', '${limit}vcodec:h264,acodec:aac',
      '--merge-output-format', has(Extra.mkv) ? 'mkv' : 'mp4',
      if (has(Extra.mkv)) ...['--remux-video', 'mkv'],
    ],
    if (subtitles) ...[
      // Solo dentro del video no deja el archivo SRT aparte.
      if (has(Extra.subtitles) || !has(Extra.embedSubs)) '--write-subs',
      if (has(Extra.autoSubs)) '--write-auto-subs',
      '--sub-langs', 'es,es-419,es-ES,en,en-US',
      '--convert-subs', 'srt',
      if (has(Extra.embedSubs)) '--embed-subs',
    ],
    if (has(Extra.cover)) '--embed-thumbnail',
    if (has(Extra.chapters)) '--embed-chapters',
    if (has(Extra.splitChapters)) '--split-chapters',
    if (has(Extra.sponsor)) ...['--sponsorblock-remove', 'sponsor'],
    if (has(Extra.thumbnail)) ...[
      '--write-thumbnail',
      '--convert-thumbnails', 'jpg',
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

/// Dirección de la miniatura si [line] la anuncia.
String? parseThumbnail(String line) {
  if (!line.startsWith(_thumbTag)) return null;
  final url = line.substring(_thumbTag.length).trim();
  return url.startsWith('http') ? url : null;
}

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
    void Function(double) onProgress, {
    Section? section,
    Set<Extra> extras = const {},
    void Function(String)? onThumbnail,
  }) async {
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
        section: section,
        extras: extras,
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
      final thumbnail = parseThumbnail(line);
      if (thumbnail != null) onThumbnail?.call(thumbnail);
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

  /// Consulta los datos de [url] sin descargar nada.
  Future<MediaInfo> probe(String url, {bool playlist = false}) async {
    final ytDlp = findTool('yt-dlp');
    if (ytDlp == null || (!Platform.isWindows && !Platform.isMacOS)) {
      throw DownloadException('No se encontró yt-dlp.');
    }
    final result = await Process.run(
      ytDlp,
      [
        '--ignore-config',
        '--encoding', 'utf-8',
        '--flat-playlist',
        playlist ? '--yes-playlist' : '--no-playlist',
        '-J',
        '--',
        url,
      ],
      environment: {
        'PATH': toolFolders().join(Platform.isWindows ? ';' : ':'),
      },
      stdoutEncoding: const Utf8Codec(allowMalformed: true),
      stderrEncoding: const Utf8Codec(allowMalformed: true),
    );
    if (result.exitCode != 0) {
      final error = const LineSplitter()
          .convert('${result.stderr}')
          .where((line) => line.startsWith('ERROR:'))
          .map((line) => line.substring(6).trim())
          .join(' ');
      throw DownloadException(
          error.isEmpty ? 'No se pudo consultar el enlace.' : error);
    }
    try {
      return parseInfo(jsonDecode('${result.stdout}') as Map<String, dynamic>);
    } on FormatException {
      throw DownloadException('yt-dlp respondió algo que no se entiende.');
    }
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
