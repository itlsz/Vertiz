import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'android.dart';
import 'sources.dart';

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
  wav('WAV'),
  photos('Fotos');

  const Choice(this.label, [this.height]);
  final String label;
  final int? height;
  bool get isAudio => height == null && this != best && this != photos;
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
  bitrate320('MP3 a 320 kbps'),
  description('Guardar descripción'),
  infoJson('Guardar datos del video'),
  simpleNames('Nombres sencillos'),
  liveStart('Directo desde el inicio');

  const Extra(this.label);
  final String label;

  /// Si tiene sentido con lo elegido: sin subtítulos en audio, por ejemplo.
  bool appliesTo(Choice choice) => switch (this) {
        _ when choice == Choice.photos => false,
        subtitles || autoSubs || embedSubs || mkv => !choice.isAudio,
        bitrate320 => choice == Choice.mp3,
        // WAV no admite imagen dentro.
        cover => choice != Choice.wav,
        _ => true,
      };
}

/// Los ajustes que se escriben: red, sesión y modo experto.
class Tune {
  const Tune({
    this.proxy = '',
    this.rate = '',
    this.cookies = '',
    this.cookieFile = '',
    this.expert = '',
  });

  Tune.fromJson(Map<String, dynamic> json)
      : proxy = json['proxy'] as String? ?? '',
        rate = json['rate'] as String? ?? '',
        cookies = json['cookies'] as String? ?? '',
        cookieFile = json['cookieFile'] as String? ?? '',
        expert = json['expert'] as String? ?? '';

  final String proxy;

  /// Velocidad máxima, como "2M".
  final String rate;

  /// Navegador del que se toma la sesión iniciada.
  final String cookies;

  /// Archivo cookies.txt exportado del navegador, si no se pudo leer directo.
  final String cookieFile;

  /// Opciones de yt-dlp escritas a mano.
  final String expert;

  bool get hasSession => cookies.isNotEmpty || cookieFile.isNotEmpty;

  Tune copyWith({String? proxy, String? rate, String? expert}) => Tune(
        proxy: proxy ?? this.proxy,
        rate: rate ?? this.rate,
        cookies: cookies,
        cookieFile: cookieFile,
        expert: expert ?? this.expert,
      );

  /// La sesión sale de un navegador o de un archivo, nunca de los dos.
  Tune withSession({String cookies = '', String cookieFile = ''}) => Tune(
        proxy: proxy,
        rate: rate,
        cookies: cookies,
        cookieFile: cookieFile,
        expert: expert,
      );

  Map<String, String> toJson() => {
        'proxy': proxy,
        'rate': rate,
        'cookies': cookies,
        'cookieFile': cookieFile,
        'expert': expert,
      };

  /// Lo que también hace falta para consultar un enlace.
  /// Con [domain], del navegador solo se toman las cookies de ese sitio; eso
  /// lo entiende gallery-dl, no yt-dlp.
  List<String> network({String? domain}) => [
        if (proxy.trim().isNotEmpty) ...['--proxy', proxy.trim()],
        if (cookies.isNotEmpty) ...[
          '--cookies-from-browser',
          domain == null ? cookies : '$cookies/$domain',
        ],
        if (cookieFile.isNotEmpty) ...['--cookies', cookieFile],
      ];
}

/// Parte el texto como lo haría una consola: espacios fuera, comillas juntas.
List<String> splitArgs(String text) => [
      for (final match
          in RegExp(r'''(?:[^\s"']+|"[^"]*"|'[^']*')+''').allMatches(text))
        match[0]!.replaceAllMapped(
            RegExp(r""""([^"]*)"|'([^']*)'"""), (m) => m[1] ?? m[2]!),
    ];

/// Opciones que ejecutan programas o cargan código: no se aceptan.
const _blocked = [
  'exec',
  'exec-before-download',
  'downloader',
  'downloader-args',
  'external-downloader',
  'external-downloader-args',
  'postprocessor-args',
  'ppa',
  'use-postprocessor',
  'ffmpeg-location',
  'config-locations',
  'plugin-dirs',
  'js-runtimes',
  'remote-components',
  'netrc-cmd',
  'alias',
  'print-to-file',
  'update-to',
];

/// La primera opción prohibida de [args], o null. yt-dlp acepta nombres
/// abreviados, así que también se rechaza cualquier comienzo de ellos.
String? blockedOption(List<String> args) => args.where((arg) {
      if (arg == '--') return true;
      if (!arg.startsWith('--')) return false;
      final name = arg.substring(2).split('=').first;
      return _blocked.any((blocked) => blocked.startsWith(name));
    }).firstOrNull;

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
    this.isList = false,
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

  /// Si es una lista, aunque no se hayan podido leer sus videos.
  final bool isList;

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
  // Un canal trae listas dentro de la lista: videos, cortos, directos.
  Iterable<Entry> read(Object? list) sync* {
    for (final entry in (list as List?) ?? const []) {
      if (entry is! Map) continue;
      if (entry['entries'] is List) {
        yield* read(entry['entries']);
      } else if ('${entry['url']}'.startsWith('http')) {
        yield Entry('${entry['url']}', '${entry['title'] ?? entry['url']}');
      }
    }
  }

  // Una publicación con varios videos trae sus datos completos: no es una
  // lista para marcar, se baja entera como un solo enlace.
  final parts = ((json['entries'] as List?) ?? const []).whereType<Map>();
  final post = parts.where((part) => part['formats'] is List).firstOrNull;
  if (post != null) {
    return parseInfo({
      ...post.cast<String, dynamic>(),
      'title': json['title'] ?? post['title'],
    });
  }

  final entries = read(json['entries']).toList();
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
    isList: json['_type'] == 'playlist',
  );
}

const _progressTag = 'VZP|';
const _fileTag = 'VZF|';
const _thumbTag = 'VZT|';
const _titleTag = 'VZN|';

/// Todos los enlaces http(s) que haya en [text], sin repetir.
List<String> extractUrls(String text) =>
    RegExp(r'https?://[^\s<>"]+', caseSensitive: false)
        .allMatches(text)
        .map((match) => match[0]!)
        .toSet()
        .toList();

String defaultOutputDir() {
  if (Platform.isAndroid) return Android.downloads;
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
  Tune tune = const Tune(),
  Song? song,
}) {
  final expert = splitArgs(tune.expert);
  final blocked = blockedOption(expert);
  if (blocked != null) {
    throw DownloadException('El modo experto no admite "$blocked".');
  }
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
    '--print', 'before_dl:$_titleTag%(title)s',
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
      // La canción se busca en YouTube, pero se guarda con sus datos.
      if (song != null) ...[
        '--parse-metadata', 'uploader:%(meta_artist)s',
        '--replace-in-metadata', 'meta_artist', r'(?s)^.*$',
        song.artist.replaceAll(r'\', r'\\'),
        '--replace-in-metadata', 'title', r'(?s)^.*$',
        song.title.replaceAll(r'\', r'\\'),
      ],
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
    if (has(Extra.description)) '--write-description',
    if (has(Extra.infoJson)) '--write-info-json',
    if (has(Extra.simpleNames)) '--restrict-filenames',
    if (has(Extra.liveStart)) '--live-from-start',
    ...tune.network(),
    if (tune.rate.trim().isNotEmpty) ...['--limit-rate', tune.rate.trim()],
    // Al final, para que lo escrito a mano mande sobre lo demás.
    ...expert,
    // Todo lo que siga a "--" es un enlace, nunca una opción.
    '--',
    url,
  ];
}

/// Los argumentos de gallery-dl, el motor de fotos.
List<String> buildGalleryArgs({
  required String url,
  required String outputDir,
  Tune tune = const Tune(),
}) =>
    [
      '--config-ignore',
      '--no-input',
      // Android tampoco admite ":" y otros signos en los nombres.
      '--windows-filenames',
      '-d', outputDir,
      // El archivo de cookies es de la persona: solo se lee.
      '-o', 'cookies-update=false',
      ...tune.network(domain: isInstagram(url) ? '.instagram.com' : null),
      if (tune.rate.trim().isNotEmpty) ...['--limit-rate', tune.rate.trim()],
      '--',
      url,
    ];

/// El motivo del fallo en una línea de gallery-dl, como "[instagram][error] …".
/// Si no pudo leer la sesión solo avisa, pero esa es la causa de lo que sigue.
String? parseGalleryError(String line) {
  if (line.contains('[error]')) return line.split('[error]').last.trim();
  final unread = line.contains('[warning] cookies: ') &&
      (line.contains('Unable to find') || line.contains('not permitted'));
  return unread ? line.split('[warning]').last.trim() : null;
}

/// Archivo que anuncia gallery-dl; los que ya estaban empiezan por "# ".
String? parseGalleryFile(String line) {
  final path = (line.startsWith('# ') ? line.substring(2) : line).trim();
  return path.isEmpty || path.startsWith('[') ? null : path;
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

/// Título del video si [line] lo anuncia.
String? parseTitle(String line) => line.startsWith(_titleTag)
    ? line.substring(_titleTag.length).trim()
    : null;

/// Donde WinGet deja los programas. Sin permisos para crear accesos directos,
/// quedan en su carpeta, que solo llega al PATH de las apps abiertas después.
List<String> _winget(String root) {
  final packages = Directory('$root\\Packages');
  return [
    '$root\\Links',
    if (packages.existsSync())
      for (final package in packages.listSync().whereType<Directory>())
        if (RegExp('yt-dlp|gallery-dl|deno', caseSensitive: false)
            .hasMatch(package.path)) ...[
          package.path,
          for (final version in package.listSync().whereType<Directory>())
            '${version.path}\\bin',
        ],
  ];
}

/// Carpetas donde buscar yt-dlp y ffmpeg.
List<String> toolFolders() {
  final env = Platform.environment;
  final local = env['LOCALAPPDATA'];
  final windows = Platform.isWindows;
  return [
    File(Platform.resolvedExecutable).parent.path,
    ...(env['PATH'] ?? env['Path'] ?? '').split(windows ? ';' : ':'),
    if (windows && local != null) ..._winget('$local\\Microsoft\\WinGet'),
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
  DownloadException(this.message, {this.needsSession = false});
  final String message;

  /// Si se arregla eligiendo dónde está abierta la cuenta.
  final bool needsSession;
  @override
  String toString() => message;
}

/// Fallos comunes de cualquier sitio: lo que dice el motor, cómo explicarlo y
/// si se arregla con la cuenta de la persona.
const _common = [
  (
    ['not a bot'],
    'El sitio pide comprobar que no eres un robot. Usa tu cuenta o prueba más '
        'tarde.',
    true
  ),
  (['confirm your age'], 'Ese video pide confirmar tu edad con tu cuenta.', true),
  (['private video'], 'Ese video es privado.', true),
  (
    ['available in your country', 'geo restrict', 'geo-restrict'],
    'Ese video no está disponible en tu país.',
    false
  ),
  (
    [
      'video unavailable',
      'video is unavailable',
      'has been removed',
      'http error 404',
      'post not available',
    ],
    'Ese contenido ya no está disponible.',
    false
  ),
  (['drm'], 'Ese contenido tiene protección anticopia.', false),
  (
    ['requested format is not available'],
    'Ese enlace no ofrece esa calidad. Elige otra.',
    false
  ),
  (['no space left'], 'No queda espacio en el disco.', false),
  (
    ['http error 429', 'too many requests'],
    'El sitio recibió demasiadas solicitudes. Espera un rato y reintenta.',
    false
  ),
  (
    ['failed to download'],
    'El sitio no entregó la foto. Puede ser por demasiadas solicitudes: espera '
        'un rato y reintenta.',
    false
  ),
  (
    ['http error 403'],
    'El sitio rechazó la descarga. Actualiza el motor en Ajustes y reintenta.',
    false
  ),
  (
    [
      'failed to resolve',
      'getaddrinfo',
      'name resolution',
      'network is unreachable',
      'connection refused',
      'timed out',
    ],
    'No hay conexión con el sitio. Revisa tu internet y reintenta.',
    false
  ),
];

/// Explica en español los fallos más comunes; los demás pasan como vienen.
DownloadException explain(String error, String url, Tune tune,
    {bool? onMac}) {
  final mac = onMac ?? Platform.isMacOS;
  // El enlace y su código pueden traer "403" o "drm" sin que sea el fallo.
  final text = error
      .toLowerCase()
      .replaceAll(url.toLowerCase(), '')
      .replaceFirst(RegExp(r'^\[[^\]]*\] [^\s:]+: '), '');
  bool has(List<String> parts) => parts.any(text.contains);
  // En Mac el sistema bloquea esos datos sin preguntar, y se ven como ausentes.
  if (mac &&
      text.contains('cookie') &&
      has(['could not find', 'unable to find', 'not permitted'])) {
    return DownloadException(
        isInstagram(url)
            ? 'No se pudo leer la sesión de ese navegador. Entra en Instagram '
                'desde aquí.'
            : 'macOS no deja leer la sesión de ese navegador. Usa un archivo '
                'de cookies.',
        needsSession: true);
  }
  if (has([
            'could not copy',
            'failed to decrypt',
            'keyring',
            'could not find',
            'unable to find',
          ]) &&
          text.contains('cookie') ||
      text.contains('app-bound')) {
    return DownloadException(
        'No se pudo leer la sesión de ese navegador. Ciérralo y reintenta, o '
        'usa un archivo de cookies.',
        needsSession: true);
  }
  if (isInstagram(url)) {
    if (text.contains('no video in this post')) {
      return DownloadException(
          'Esa publicación es de fotos. Elige la pestaña Fotos.');
    }
    if (has(['401', '403', 'login', 'log in', 'rate-limit', 'cookies',
            'challenge', 'empty media response', 'unreachable', 'home page']) ||
        // Sin sesión, Instagram limita enseguida.
        !tune.hasSession && text.contains('429')) {
      return _instagramSession(tune);
    }
    if (text.contains('could not be found')) {
      return DownloadException(
          'Instagram no encontró esa cuenta, o tu sesión está cerrada.',
          needsSession: true);
    }
  }
  if (text.startsWith('unsupported url')) {
    return DownloadException(
        'Ese enlace no se reconoce aquí. Si no es de fotos, elige Video o Audio.');
  }
  for (final (parts, message, session) in _common) {
    if (has(parts)) return DownloadException(message, needsSession: session);
  }
  return DownloadException(error);
}

DownloadException _instagramSession(Tune tune) => DownloadException(
    tune.hasSession
        ? 'Instagram no aceptó tu sesión. Entra otra vez.'
        : 'Instagram pide tu sesión. Entra con tu cuenta.',
    needsSession: true);

/// Una descarga en marcha, para poder cancelarla sin tocar las demás.
class Job {
  bool _cancelled = false;
  void Function()? _stop;
  bool get cancelled => _cancelled;

  /// Cómo se detiene lo que está corriendo ahora. Si ya se canceló, se detiene
  /// enseguida.
  set onCancel(void Function()? stop) {
    _stop = stop;
    if (_cancelled) stop?.call();
  }

  void cancel() {
    _cancelled = true;
    _stop?.call();
  }
}

class Downloader {
  /// Descarga [url] y devuelve la ruta del archivo, o null si se canceló.
  Future<String?> download(
    String url,
    Choice choice,
    String outputDir,
    void Function(double) onProgress, {
    required Job job,
    Section? section,
    Set<Extra> extras = const {},
    Tune tune = const Tune(),
    void Function(String)? onThumbnail,
    void Function(String)? onTitle,
  }) async {
    if (choice == Choice.photos) return _photos(url, outputDir, tune, job);
    Song? song;
    if (isSpotify(url)) {
      song = await _song(url);
      // Se pudo cancelar mientras se consultaba.
      if (job.cancelled) return null;
      // De Spotify solo sale audio.
      if (!choice.isAudio) choice = Choice.mp3;
    }
    String? path;
    var error = '';
    void onLine(String line) {
      final progress = parseProgress(line);
      if (progress != null) onProgress(progress);
      path = parseFile(line) ?? path;
      final thumbnail = parseThumbnail(line);
      if (thumbnail != null) onThumbnail?.call(thumbnail);
      final title = parseTitle(line);
      if (title != null) onTitle?.call(title);
    }

    void onError(String line) {
      if (line.startsWith('ERROR:')) error = line.substring(6).trim();
    }

    List<String> args(String? ffmpegDir) => buildArgs(
          url: song?.search ?? url,
          song: song,
          choice: choice,
          outputDir: outputDir,
          ffmpegDir: ffmpegDir,
          section: section,
          extras: extras,
          tune: tune,
        );

    final int code;
    if (Platform.isAndroid) {
      Directory(outputDir).createSync(recursive: true);
      // El motor de Android ya sabe dónde está su FFmpeg.
      final result = await _runAndroid(args(null), job, onLine);
      const LineSplitter().convert(result.err).forEach(onError);
      code = result.ok ? 0 : 1;
    } else {
      code = await _runDesktop(args, outputDir, job, onLine, onError);
    }

    if (job.cancelled) return null;
    final file = path;
    if (code != 0 || file == null) {
      if (error.isEmpty) {
        throw DownloadException('No se pudo descargar (código $code).');
      }
      throw explain(error, url, tune);
    }
    return file;
  }

  Future<Song> _song(String url) async {
    final Song? song;
    try {
      song = await fetchSpotify(url);
    } on IOException {
      throw DownloadException('No se pudo consultar Spotify.');
    }
    if (song == null) {
      throw DownloadException(
          'De Spotify solo se admiten canciones sueltas.');
    }
    return song;
  }

  /// Fotos, carruseles y stories, con gallery-dl.
  Future<String?> _photos(
      String url, String outputDir, Tune tune, Job job) async {
    if (needsSession(url) && !tune.hasSession) {
      throw _instagramSession(tune);
    }
    Directory(outputDir).createSync(recursive: true);
    final args = buildGalleryArgs(url: url, outputDir: outputDir, tune: tune);
    String? file;
    String? error;
    void onLine(String line) => file ??= parseGalleryFile(line);
    void onError(String line) => error ??= parseGalleryError(line);

    final int code;
    if (Platform.isAndroid) {
      final result = await _runAndroid(args, job, onLine, photos: true);
      const LineSplitter().convert(result.err).forEach(onError);
      code = result.ok ? 0 : 1;
    } else {
      final tool = findTool('gallery-dl');
      if (tool == null) {
        throw DownloadException(
            'Falta gallery-dl, el motor de fotos. Instálalo desde Ajustes.');
      }
      code = await _run(tool, args, job, onLine, onError);
    }

    if (job.cancelled) return null;
    final reason = error;
    if (file == null && reason != null) throw explain(reason, url, tune);
    if (file == null) {
      throw DownloadException(
          'No se encontraron fotos en ese enlace (código $code).');
    }
    return file;
  }

  Future<({bool ok, String out, String err})> _runAndroid(
    List<String> args,
    Job job,
    void Function(String) onLine, {
    bool photos = false,
  }) async {
    final id = Android.newId();
    job.onCancel = () => Android.cancel(id);
    final result =
        await Android.run(args, id: id, photos: photos, onLine: onLine);
    job.onCancel = null;
    return result;
  }

  /// En el computador yt-dlp y FFmpeg son programas aparte.
  Future<int> _runDesktop(
    List<String> Function(String? ffmpegDir) args,
    String outputDir,
    Job job,
    void Function(String) onLine,
    void Function(String) onError,
  ) async {
    if (!Platform.isWindows && !Platform.isMacOS) {
      throw DownloadException(
          'Las descargas todavía no funcionan en este sistema.');
    }
    final ytDlp = findTool('yt-dlp');
    final ffmpeg = findTool('ffmpeg');
    if (ytDlp == null || ffmpeg == null) {
      throw DownloadException(
          'Falta ${ytDlp == null ? 'yt-dlp' : 'ffmpeg'}. Instálalo desde '
          'Ajustes.');
    }
    Directory(outputDir).createSync(recursive: true);
    return _run(ytDlp, args(File(ffmpeg).parent.path), job, onLine, onError);
  }

  /// Corre un programa y entrega lo que dice, línea por línea.
  Future<int> _run(
    String tool,
    List<String> args,
    Job job,
    void Function(String) onLine,
    void Function(String) onError,
  ) async {
    final process = await Process.start(
      tool,
      args,
      // Cada programa también necesita encontrar a los demás, como Deno.
      environment: {
        'PATH': toolFolders().join(Platform.isWindows ? ';' : ':'),
        'PYTHONIOENCODING': 'utf-8',
      },
    );
    job.onCancel = () => _kill(process);

    Stream<String> lines(Stream<List<int>> stream) => stream
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter());

    final out = lines(process.stdout).forEach(onLine);
    final err = lines(process.stderr).forEach(onError);
    final code = await process.exitCode;
    await Future.wait([out, err]);
    job.onCancel = null;
    return code;
  }

  /// También hay que terminar a ffmpeg y demás procesos hijos.
  static void _kill(Process process) {
    if (Platform.isWindows) {
      Process.run('taskkill', ['/T', '/F', '/PID', '${process.pid}']);
    } else {
      Process.run('pkill', ['-P', '${process.pid}'])
          .whenComplete(process.kill);
    }
  }

  /// Consulta los datos de [url] sin descargar nada.
  Future<MediaInfo> probe(String url,
      {bool playlist = false, Tune tune = const Tune()}) async {
    if (isSpotify(url)) {
      final song = await _song(url);
      return MediaInfo(
        title: song.title,
        uploader: '${song.artist} · se busca en YouTube',
        thumbnail: song.cover,
      );
    }
    final args = [
      ...tune.network(),
      '--ignore-config',
      '--encoding', 'utf-8',
      '--flat-playlist',
      playlist ? '--yes-playlist' : '--no-playlist',
      '-J',
      '--',
      url,
    ];
    final bool ok;
    final String out, err;
    if (Platform.isAndroid) {
      (ok: ok, out: out, err: err) =
          await Android.run(args, id: Android.newId());
    } else {
      final ytDlp = findTool('yt-dlp');
      if (ytDlp == null || (!Platform.isWindows && !Platform.isMacOS)) {
        throw DownloadException('No se encontró yt-dlp.');
      }
      final result = await Process.run(
        ytDlp,
        args,
        environment: {
          'PATH': toolFolders().join(Platform.isWindows ? ';' : ':'),
        },
        stdoutEncoding: const Utf8Codec(allowMalformed: true),
        stderrEncoding: const Utf8Codec(allowMalformed: true),
      );
      ok = result.exitCode == 0;
      out = '${result.stdout}';
      err = '${result.stderr}';
    }
    if (!ok) {
      final error = const LineSplitter()
          .convert(err)
          .where((line) => line.startsWith('ERROR:'))
          .map((line) => line.substring(6).trim())
          .join(' ');
      if (error.isEmpty) {
        throw DownloadException('No se pudo consultar el enlace.');
      }
      throw explain(error, url, tune);
    }
    try {
      return parseInfo(jsonDecode(out) as Map<String, dynamic>);
    } on FormatException {
      throw DownloadException('No se pudo leer la respuesta del motor.');
    }
  }
}
