import 'dart:async';
import 'dart:io';

import 'package:desktop_webview_window/desktop_webview_window.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vertiz/app_state.dart';
import 'package:vertiz/downloader.dart';
import 'package:vertiz/instagram.dart';
import 'package:vertiz/engine.dart';
import 'package:vertiz/links.dart';
import 'package:vertiz/self_update.dart';
import 'package:vertiz/sources.dart';
import 'package:vertiz/main.dart';
import 'package:vertiz/update.dart';

/// Motor de mentira: cada descarga termina cuando la prueba lo decide.
class FakeDownloader extends Downloader {
  final pending = <Completer<String?>>[];
  final tunes = <Tune>[];
  final progress = <void Function(double)>[];

  /// Lo que responde al consultar un enlace.
  MediaInfo info = const MediaInfo(title: 'Video de prueba', heights: {720: null});
  Completer<void>? gate;

  @override
  Future<String?> download(String url, Choice choice, String outputDir,
      void Function(double) onProgress,
      {required Job job,
      Section? section,
      Set<Extra> extras = const {},
      Tune tune = const Tune(),
      void Function(String)? onThumbnail,
      void Function(String)? onTitle}) {
    final completer = Completer<String?>();
    pending.add(completer);
    tunes.add(tune);
    progress.add(onProgress);
    job.onCancel = () => completer.complete(null);
    return completer.future;
  }

  @override
  Future<MediaInfo> probe(String url,
      {bool playlist = false, Tune tune = const Tune()}) async {
    await gate?.future;
    return info;
  }
}

void main() {
  test('saca todos los enlaces sin repetirlos', () {
    expect(extractUrls('a https://x.co/1\nhttps://x.co/2 https://x.co/1'),
        ['https://x.co/1', 'https://x.co/2']);
    expect(extractUrls('--exec calc'), isEmpty);
  });

  test('cada calidad pide lo suyo y el enlace va al final', () {
    for (final choice in Choice.values) {
      final args =
          buildArgs(url: 'https://x.co/a', choice: choice, outputDir: 'd');
      expect(args.sublist(args.length - 2), ['--', 'https://x.co/a']);
      expect(args.contains('-x'), choice.isAudio);
    }
    final args = buildArgs(
        url: 'https://x.co/a', choice: Choice.p720, outputDir: 'd');
    expect(args, contains('res:720,vcodec:h264,acodec:aac'));
  });

  test('los cajones añaden sus opciones solo donde sirven', () {
    List<String> args(Choice choice) => buildArgs(
        url: 'https://x.co/a',
        choice: choice,
        outputDir: 'd',
        extras: Extra.values.toSet());
    expect(args(Choice.p720),
        containsAll(['--embed-subs', '--sponsorblock-remove', 'mkv']));
    expect(args(Choice.mp3), contains('320K'));
    expect(args(Choice.mp3), isNot(contains('--write-subs')));
    expect(args(Choice.wav), isNot(contains('--embed-thumbnail')));
    expect(args(Choice.wav).last, 'https://x.co/a');
  });

  test('el modo experto respeta comillas y rechaza ejecutar programas', () {
    expect(splitArgs('--retries 5 -o "mi video.%(ext)s"'),
        ['--retries', '5', '-o', 'mi video.%(ext)s']);
    for (final bad in ['--exec calc', '--exe=calc', '--downloader x', '--']) {
      expect(blockedOption(splitArgs(bad)), isNotNull, reason: bad);
    }
    expect(blockedOption(splitArgs('--retries 5 --write-comments')), isNull);
    final args = buildArgs(
        url: 'https://x.co/a',
        choice: Choice.p720,
        outputDir: 'd',
        tune: const Tune(rate: '2M', cookies: 'firefox', expert: '--retries 5'));
    expect(args, containsAllInOrder(['--limit-rate', '2M', '--retries', '5']));
    expect(args, containsAllInOrder(['--cookies-from-browser', 'firefox']));
    expect(args.sublist(args.length - 2), ['--', 'https://x.co/a']);
  });

  test('lee el avance y la ruta del archivo', () {
    expect(parseProgress('VZP| 42.5%'), closeTo(0.425, 1e-9));
    expect(parseProgress('VZP|N/A'), isNull);
    expect(parseFile(r'VZF|C:\a\b c.mp4'), r'C:\a\b c.mp4');
    expect(parseThumbnail('VZT|https://x.co/a.jpg'), 'https://x.co/a.jpg');
    expect(parseThumbnail('VZT|NA'), isNull);
  });

  test('la cola descarga de uno en uno y guarda el historial', () async {
    final engine = FakeDownloader();
    final state = AppState(downloader: engine)..parallel = 1;

    expect(state.add('https://x.co/1 https://x.co/2'), 2);
    expect(engine.pending, hasLength(1));
    expect(state.queue[1].status, Status.waiting);

    engine.pending[0].complete('uno.mp4');
    await pumpEventQueue();
    expect(state.queue[0].status, Status.done);
    expect(state.history, ['uno.mp4']);
    expect(engine.pending, hasLength(2));

    state.remove(state.queue[1]);
    await pumpEventQueue();
    expect(state.queue[1].status, Status.cancelled);
  });

  test('descarga varias a la vez, sin pasar del límite', () async {
    final engine = FakeDownloader();
    final state = AppState(downloader: engine);
    state.add('https://x.co/1 https://x.co/2 https://x.co/3');
    expect(engine.pending, hasLength(2));
    engine.progress[0](0.5);
    engine.progress[1](0.1);
    expect(state.progress, closeTo(0.3, 1e-9));

    // Cancelar una no toca la otra, y la que espera toma su lugar.
    state.remove(state.queue[0]);
    await pumpEventQueue();
    expect(state.queue.map((item) => item.status),
        [Status.cancelled, Status.running, Status.running]);

    // El mismo enlace nunca se baja dos veces al mismo tiempo.
    state.runTogether(3);
    state.add('https://x.co/2');
    expect(engine.pending, hasLength(3));
    engine.pending[1].complete('dos.mp4');
    await pumpEventQueue();
    expect(state.queue.last.status, Status.running);
  });

  test('entiende los tiempos y arma el recorte', () {
    expect(parseTime('1:02:03'), 3723);
    expect(parseTime('2:05'), 125);
    expect(parseTime('abc'), isNull);
    final args = buildArgs(
        url: 'https://x.co/a',
        choice: Choice.mp3,
        outputDir: 'd',
        section: const Section(80, 125));
    expect(args, contains('*80-125'));
  });

  test('lee calidades y listas de la respuesta de yt-dlp', () {
    final video = parseInfo({
      'title': 't',
      'formats': [
        {'vcodec': 'none', 'filesize': 10},
        {'vcodec': 'avc1', 'acodec': 'none', 'height': 720, 'filesize': 100},
      ],
    });
    expect(video.sizeFor(Choice.p720), 110);
    expect(video.offers(Choice.p1080), isFalse);
    expect(video.offers(Choice.p480), isFalse);
    final short = parseInfo({
      'formats': [
        {'vcodec': 'avc1', 'height': 1920, 'width': 1080},
      ],
    });
    expect(short.offers(Choice.p1080), isTrue);
    expect(short.offers(Choice.p2160), isFalse);
    final list = parseInfo({
      'entries': [
        {'url': 'https://x.co/1', 'title': 'uno'},
        {'url': '--exec calc'},
      ],
    });
    expect(list.entries.map((e) => e.title), ['uno']);
  });

  testWidgets('al pegar un enlace carga solo sus calidades', (tester) async {
    await tester.pumpWidget(VertizApp(AppState(downloader: FakeDownloader())));
    await tester.enterText(find.byType(TextField).first, 'https://x.co/a');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Video de prueba'), findsOneWidget);
    expect(find.text('720p'), findsOneWidget);
    expect(find.text('1080p'), findsNothing);
    expect(find.text('MP3'), findsNothing);
    await tester.ensureVisible(find.text('AUDIO'));
    await tester.tap(find.text('AUDIO'));
    await tester.pumpAndSettle();
    expect(find.text('MP3'), findsOneWidget);
  });

  testWidgets('avisa si no hay un enlace', (tester) async {
    await tester.pumpWidget(VertizApp(AppState(downloader: FakeDownloader())));
    await tester.ensureVisible(find.text('DESCARGAR'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DESCARGAR'));
    await tester.pump();
    expect(find.text('Pega un enlace que empiece por http.'), findsOneWidget);
  });

  test('lee una canción de Spotify', () {
    final song = parseSpotify(
        '<meta property="og:type" content="music.song"/>'
        '<meta property="og:title" content="Tú &amp; yo"/>'
        '<meta property="og:description" content="Ana · Disco · Song · 2020"/>')!;
    expect((song.title, song.artist), ('Tú & yo', 'Ana'));
    expect(parseSpotify('<meta property="og:title" content="Lista"/>'), isNull);
    final args = buildArgs(
        url: song.search, song: song, choice: Choice.mp3, outputDir: 'x');
    expect(args.last, 'ytsearch1:Ana Tú & yo');
    expect(args, contains('Tú & yo'));
  });

  test('reconoce fotos y protege el enlace de gallery-dl', () {
    expect(looksLikePhotos('https://www.tiktok.com/@a/photo/1'), isTrue);
    expect(looksLikePhotos('https://www.instagram.com/stories/a/'), isTrue);
    expect(looksLikePhotos('https://youtu.be/abc'), isFalse);
    final args = buildGalleryArgs(url: '-x', outputDir: 'x');
    expect(args.sublist(args.length - 2), ['--', '-x']);
    expect(args, contains('--windows-filenames'));
    expect(parseGalleryFile('# C:/a.jpg'), 'C:/a.jpg');
    expect(
        explain('Failed to download a.jpg', 'https://x.co/a', const Tune())
            .message,
        contains('reintenta'));
  });

  test('sabe qué versión es más nueva', () {
    expect(isNewer('0.4.0', '0.3.9'), isTrue);
    expect(isNewer('v0.10.0', '0.9.0'), isTrue);
    expect(isNewer('0.3.0', '0.3.0'), isFalse);
    expect(isNewer('0.2.9', '0.3.0'), isFalse);
    expect(isNewer('cualquier cosa', '0.3.0'), isFalse);
    // Si se olvida cambiar una de las dos, el aviso mentiría.
    expect(File('pubspec.yaml').readAsStringSync(),
        contains('version: $appVersion+'));
  });

  test('busca novedades una vez al día y las recuerda', () async {
    final folder = Directory.systemTemp.createTempSync('vertiz');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/datos.json');
    var asked = 0;
    Future<String?> app() async {
      asked++;
      return '99.0.0';
    }

    Future<List<String>?> engine() async => ['ffmpeg'];

    final day = DateTime(2027, 1, 1, 12);
    final state = AppState(downloader: FakeDownloader(), file: file);
    await state.checkUpdates(
        app: () async => null, engine: () async => null, now: day);
    expect(state.hasNews, isFalse);
    await state.checkUpdates(app: app, engine: engine, now: day);
    await state.checkUpdates(
        app: app, engine: engine, now: day.add(const Duration(hours: 5)));
    expect((asked, state.newVersion), (1, '99.0.0'));

    final again = AppState(downloader: FakeDownloader(), file: file);
    expect((again.newVersion, again.engineUpdates.single), ('99.0.0', 'ffmpeg'));
    await again.checkUpdates(
        app: app, engine: engine, now: day.add(const Duration(hours: 25)));
    expect(asked, 2);
  });

  test('actualiza solo lo atrasado del motor', () async {
    final state = AppState(downloader: FakeDownloader());
    final updated = <String>[];
    Future<bool> update(List<String> names) async {
      updated.addAll(names);
      return true;
    }

    expect(await state.updateEngine(check: () async => [], update: update),
        'El motor está al día.');
    expect(updated, isEmpty);
    expect(
        await state.updateEngine(
            check: () async => ['deno'], update: (_) async => false),
        contains('No se pudo'));
    expect(state.engineUpdates, ['deno']);
    await state.updateEngine(check: () async => ['deno'], update: update);
    expect((updated.single, state.engineUpdates.isEmpty), ('deno', true));
    expect(await state.updateEngine(check: () async => null, update: update),
        contains('No se pudieron buscar'));

    // Cambiar el motor a media descarga la rompería.
    state.add('https://x.co/1');
    expect(await state.updateEngine(check: () async => ['deno'], update: update),
        contains('Actualiza cuando'));
  });

  test('lee la tabla de WinGet', () {
    expect(
        parseWinget('Nombre     Id              Versión Disponible Origen\r\n'
            '---------------------------------------\r\n'
            'gallery-dl mikf.gallery-dl 1.32.8  1.32.23   winget\r\n'
            'Otro       yt-dlp.yt-dlp.nightly 1 2 winget\r\n'),
        ['gallery-dl']);
    expect(parseWinget(''), isEmpty);
  });

  test('lee lo que responde Homebrew', () {
    expect(
        parseBrew('{"formulae":[{"name":"ffmpeg","pinned":false},'
            '{"name":"deno","pinned":true}],"casks":[]}'),
        ['ffmpeg']);
  });

  testWidgets('Ajustes muestra la versión y lo nuevo', (tester) async {
    final state = AppState(downloader: FakeDownloader());
    await tester.pumpWidget(VertizApp(state));
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    expect(find.text('Versión $appVersion'), findsOneWidget);
    expect(find.text('Actualizar'), findsNothing);
    await state.checkUpdates(
        app: () async => '99.0.0', engine: () async => const []);
    await tester.pumpAndSettle();
    expect(find.text('Nueva versión disponible: 99.0.0'), findsOneWidget);
    expect(find.text('Actualizar'), findsOneWidget);
    expect(find.byTooltip('Ajustes: hay una versión nueva'), findsOneWidget);
  });

  test('recuerda la calidad de video y el formato de audio', () {
    final folder = Directory.systemTemp.createTempSync('vertiz');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/datos.json');
    AppState open() => AppState(downloader: FakeDownloader(), file: file);

    open()
      ..choose(Choice.p720)
      ..choose(Choice.flac)
      ..update(outputDir: '/otra')
      // Lo que pide un enlace no cambia lo de siempre.
      ..adapt(Choice.p360)
      ..choose(Choice.photos);
    final state = open();
    expect((state.video, state.audio, state.choice),
        (Choice.p720, Choice.flac, Choice.flac));
    expect(state.outputDir, '/otra');
    // Cambiar el video en Ajustes no quita el audio elegido.
    state.prefer(Choice.p1440);
    expect((state.video, state.choice), (Choice.p1440, Choice.flac));

    file.writeAsStringSync(
        '{"history":[],"outputDir":"/vieja","choice":"p480"}');
    final old = open();
    expect((old.video, old.audio, old.choice),
        (Choice.p480, Choice.mp3, Choice.p480));
  });

  testWidgets('un video sin esa calidad no cambia la de siempre',
      (tester) async {
    final state = AppState(downloader: FakeDownloader());
    await tester.pumpWidget(VertizApp(state));
    await tester.enterText(find.byType(TextField).first, 'https://youtu.be/a');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect((state.choice, state.video), (Choice.p720, Choice.p1080));
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pump();
    expect(state.choice, Choice.p1080);
  });

  test('explica en español lo que pide Instagram', () {
    const post = 'https://www.instagram.com/p/abc/';
    const raw = "HttpError: '401 Unauthorized' for 'https://x'";
    final without = explain(raw, post, const Tune());
    expect(without.needsSession, isTrue);
    expect(without.message, contains('pide tu sesión'));
    final wrong = explain(raw, post, const Tune(cookies: 'edge'));
    expect(wrong.message, contains('no aceptó'));
    const expired = 'HTTP redirect to home page (https://www.instagram.com/)';
    expect(explain(expired, post, const Tune(cookieFile: '/a')).message,
        contains('Entra otra vez'));
    const limit = 'HTTP Error 429: Too Many Requests';
    expect(explain(limit, post, const Tune()).needsSession, isTrue);
    expect(explain(limit, post, const Tune(cookies: 'edge')).message,
        contains('demasiadas'));
    // El código de la publicación no debe confundirse con un fallo.
    const photos = '[Instagram] C403login: There is no video in this post';
    expect(explain(photos, post, const Tune()).needsSession, isFalse);
    expect(explain(photos, post, const Tune()).message, contains('Fotos'));
    expect(explain(raw, 'https://x.co/a', const Tune()).message, raw);
    expect(isInstagram('https://noinstagram.com/p/a'), isFalse);
  });

  test('explica en español los fallos comunes de otros sitios', () {
    String message(String error) =>
        explain(error, 'https://x.co/a', const Tune()).message;
    expect(message("[youtube] a: Sign in to confirm you're not a bot"),
        contains('robot'));
    expect(message('[youtube] a: Private video'), 'Ese video es privado.');
    expect(message('unable to download: <urlopen error timed out>'),
        contains('internet'));
    expect(message('[x] a: HTTP Error 403: Forbidden'), contains('motor'));
  });

  test('una publicación con varios videos no es una lista', () {
    final info = parseInfo({
      'title': 'Publicación',
      'entries': [
        {'title': 'a', 'formats': [{'height': 720, 'vcodec': 'h264'}]},
        {'title': 'b', 'formats': [{'height': 720, 'vcodec': 'h264'}]},
      ],
    });
    expect(info.isList, isFalse);
    expect(info.title, 'Publicación');
    expect(info.heights.keys, [720]);
  });

  test('un fallo imprevisto no traba la cola', () async {
    final engine = FakeDownloader();
    final state = AppState(downloader: engine)..parallel = 1;
    state.add('https://x.co/1 https://x.co/2');
    engine.pending.last.completeError(StateError('raro'));
    await pumpEventQueue();
    expect(state.queue.first.status, Status.failed);
    expect(state.queue.last.status, Status.running);
  });

  test('la cola espera mientras se actualiza el motor', () async {
    final engine = FakeDownloader();
    final state = AppState(downloader: engine);
    final gate = Completer<bool>();
    final update = state.updateEngine(
        check: () async => ['yt-dlp'], update: (_) => gate.future);
    await pumpEventQueue();
    state.add('https://x.co/1');
    expect(engine.pending, isEmpty);
    gate.complete(true);
    expect(await update, 'Actualizado: yt-dlp.');
    expect(state.queue.single.status, Status.running);
  });

  test('la sesión de Instagram no llega a otros sitios', () {
    const tune = Tune(cookies: 'edge');
    expect(
        buildGalleryArgs(
            url: 'https://www.instagram.com/p/a/', outputDir: 'x', tune: tune),
        containsAllInOrder(['--cookies-from-browser', 'edge/.instagram.com']));
    expect(tune.withSession(cookieFile: 'c.txt').network(),
        ['--cookies', 'c.txt']);
  });

  test('reintentar usa la sesión recién elegida', () async {
    final engine = FakeDownloader();
    final state = AppState(downloader: engine);
    state.add('https://www.instagram.com/stories/a/');
    engine.pending.last
        .completeError(DownloadException('sin sesión', needsSession: true));
    await pumpEventQueue();
    expect(state.queue.single.needsSession, isTrue);

    state
      ..useSession(state.queue.single.url, cookies: 'firefox')
      ..retry(state.queue.single);
    expect(engine.tunes.last.cookies, 'firefox');
    expect(state.queue.single.needsSession, isFalse);
    // Lo demás sigue sin sesión.
    expect(state.tune.hasSession, isFalse);
    engine.pending.last.complete('a.jpg');
    await pumpEventQueue();
    state.add('https://youtu.be/abc');
    expect(engine.tunes.last.hasSession, isFalse);
    engine.pending.last.completeError(DownloadException('falló'));
    await pumpEventQueue();

    state.adjust(state.tune.copyWith(rate: '2M'));
    state.retry(state.queue.last);
    expect(engine.tunes.last.rate, '2M');
  });

  test('reconoce listas y canales, no videos sueltos', () {
    for (final list in [
      'https://www.youtube.com/playlist?list=PL1',
      'https://youtube.com/@canal/videos',
      'https://soundcloud.com/a/sets/b',
      'https://www.tiktok.com/@usuario',
      'https://www.instagram.com/usuario/',
    ]) {
      expect(looksLikeList(list), isTrue, reason: list);
    }
    for (final single in [
      'https://www.youtube.com/watch?v=a&list=PL1',
      'https://youtu.be/a',
      'https://soundcloud.com/a/b',
      'https://www.youtube.com/shorts/a',
      'https://www.tiktok.com/@usuario/video/1',
      'https://www.instagram.com/reel/a/',
    ]) {
      expect(looksLikeList(single), isFalse, reason: single);
    }
    final channel = parseInfo({
      '_type': 'playlist',
      'entries': [
        {
          'entries': [
            {'url': 'https://x.co/1', 'title': 'uno'}
          ]
        },
      ],
    });
    expect((channel.isList, channel.entries.length), (true, 1));
  });

  testWidgets('una lista no se descarga sin mostrarla', (tester) async {
    final engine = FakeDownloader()
      ..gate = Completer<void>()
      ..info = const MediaInfo(title: 'Lista', isList: true, entries: [
        Entry('https://x.co/1', 'uno'),
        Entry('https://x.co/2', 'dos'),
      ]);
    final state = AppState(downloader: engine);
    await tester.pumpWidget(VertizApp(state));
    await tester.enterText(find.byType(TextField).first,
        'https://www.youtube.com/playlist?list=PL1');
    await tester.ensureVisible(find.text('DESCARGAR'));
    await tester.tap(find.text('DESCARGAR'));
    await tester.pump(const Duration(seconds: 1));
    expect(state.queue, isEmpty);
    expect(find.textContaining('Es una lista'), findsOneWidget);
    engine.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('uno'), findsOneWidget);
    await tester.ensureVisible(find.text('DESCARGAR'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DESCARGAR'));
    await tester.pump(const Duration(seconds: 1));
    expect(state.queue.map((item) => item.url),
        ['https://x.co/1', 'https://x.co/2']);
  });

  testWidgets('tras un enlace de fotos vuelve a lo de antes', (tester) async {
    final state = AppState(downloader: FakeDownloader())
      ..choose(Choice.mp3);
    await tester.pumpWidget(VertizApp(state));
    final field = find.byType(TextField).first;
    await tester.enterText(field, 'https://www.tiktok.com/@a/photo/1');
    await tester.pump();
    expect(state.choice, Choice.photos);
    await tester.enterText(field, 'https://youtu.be/abc');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(state.choice, Choice.mp3);
    expect(find.text('Video de prueba'), findsOneWidget);
  });

  test('explica cuando no se puede leer el navegador', () {
    const story = 'https://www.instagram.com/stories/a/';
    const edge = Tune(cookies: 'edge');
    final reason = parseGalleryError('[instagram][warning] cookies: Unable to '
        "find edge cookies database in '/a/Microsoft Edge'");
    expect(reason, startsWith('cookies: Unable to find'));
    expect(parseGalleryError('[instagram][error] NotFoundError: x'),
        'NotFoundError: x');
    expect(
        parseGalleryError('[instagram][warning] cookies: instagram.com/a will '
            'expire in less than 2 hours'),
        isNull);
    for (final error in [
      reason!,
      "cookies: [Errno 1] Operation not permitted: 'Cookies.binarycookies'",
      'could not find edge cookies database in "/a/Microsoft Edge"',
    ]) {
      final result = explain(error, story, edge, onMac: true);
      expect(result.message, contains('Entra en Instagram'));
      expect(result.needsSession, isTrue);
      expect(explain(error, 'https://x.co/a', edge, onMac: true).message,
          contains('archivo de cookies'));
    }
    expect(explain(reason, story, edge, onMac: false).message,
        contains('Ciérralo'));
  });

  test('instala lo que falta del motor y solo eso', () async {
    final state = AppState(downloader: FakeDownloader());
    expect(state.engineReady, isTrue);
    var missing = ['yt-dlp', 'gallery-dl'];
    final installed = <String>[];
    Future<String?> run({bool ready = true, bool works = true}) =>
        state.installEngine(
          ready: () async => ready,
          install: (name) async {
            installed.add(name);
            if (works) missing = [...missing]..remove(name);
          },
          find: () => missing,
        );
    state.checkEngine(find: () => missing);
    expect(state.engineReady, isFalse);
    expect(await run(ready: false), contains(installer));
    expect(state.needsInstaller, isTrue);
    expect(installed, isEmpty);
    expect(await run(works: false), contains('yt-dlp, gallery-dl'));
    expect(await run(), isNull);
    expect(installed.skip(2), ['yt-dlp', 'gallery-dl']);
    expect((state.engineReady, state.installing), (true, null));
    // Sin el motor de fotos solo se avisa al elegir Fotos.
    state.checkEngine(find: () => ['gallery-dl']);
    expect(state.engineReady, isTrue);
    state.adapt(Choice.photos);
    expect(state.engineReady, isFalse);
  });

  testWidgets('el boleto del motor aparece y se quita al instalar',
      (tester) async {
    final state = AppState(downloader: FakeDownloader())
      ..checkEngine(find: () => ['yt-dlp']);
    await tester.pumpWidget(VertizApp(state));
    expect(find.text('INSTALAR'), findsOneWidget);
    final gate = Completer<void>();
    final work = state.installEngine(
        ready: () async => true, install: (_) => gate.future, find: () => []);
    await tester.pump();
    expect(find.text('ESPERA'), findsOneWidget);
    expect(find.textContaining('Instalando yt-dlp'), findsOneWidget);
    gate.complete();
    await work;
    await tester.pump();
    expect(find.text('FALTA EL MOTOR'), findsNothing);
  });

  test('avisa una vez al terminar la cola, sin contar lo cancelado', () async {
    final engine = FakeDownloader();
    final notices = <String>[];
    final state = AppState(
        downloader: engine,
        notice: (title, body) async => notices.add('$title: $body'))
      ..parallel = 1;
    Future<void> settle() => Future<void>.delayed(Duration.zero);
    state.add('https://x.co/1');
    engine.pending.last.complete('/a.mp4');
    await settle();
    expect(notices, ['Descarga lista: https://x.co/1']);
    state.add('https://x.co/2 https://x.co/3 https://x.co/4');
    engine.pending.last.complete('/b.mp4');
    await settle();
    engine.pending.last.completeError(DownloadException('no'));
    await settle();
    expect(notices, hasLength(1));
    engine.pending.last.complete(null);
    await settle();
    expect(notices.last, 'Descargas terminadas: Listas: 1. Con error: 1.');
    state.add('https://x.co/5');
    engine.pending.last.complete(null);
    await settle();
    expect(notices, hasLength(2));
  });

  test('guarda la sesión de Instagram al entrar, y solo la suya', () {
    WebviewCookie cookie(String name, String domain, {DateTime? expires}) =>
        WebviewCookie(
          name: name,
          value: 'valor',
          domain: domain,
          path: '/',
          expires: expires,
          secure: true,
          httpOnly: true,
          sessionOnly: expires == null,
        );
    final before = [cookie('csrftoken', '.instagram.com')];
    expect(sessionFrom(before), isNull);
    expect(sessionFrom([cookie('sessionid', '.noinstagram.com')]), isNull);
    final lines = sessionFrom([
      ...before,
      cookie('sessionid', '.instagram.com', expires: DateTime.utc(2030)),
      cookie('c_user', '.facebook.com'),
    ])!
        .trim()
        .split('\n');
    expect(lines, hasLength(3));
    expect(lines.first, '# Netscape HTTP Cookie File');
    expect(lines.last,
        '.instagram.com\tTRUE\t/\tTRUE\t1893456000\tsessionid\tvalor');
    expect(int.parse(lines[1].split('\t')[4]),
        greaterThan(DateTime.now().millisecondsSinceEpoch ~/ 1000));
  });

  testWidgets('en Instagram se entra desde Vertiz', (tester) async {
    final state = AppState(downloader: FakeDownloader());
    await tester.pumpWidget(VertizApp(state));
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Entrar en Instagram'), 200);
    expect(find.text('Edge'), findsNothing);
    state.useInstagram(cookieFile: '/a/instagram.txt');
    await tester.pumpAndSettle();
    expect(find.text('Cerrar sesión'), findsOneWidget);
    expect(find.text('Entrar en Instagram'), findsNothing);
  });

  testWidgets('la cola ofrece elegir la sesión', (tester) async {
    final engine = FakeDownloader();
    final state = AppState(downloader: engine);
    await tester.pumpWidget(VertizApp(state));
    state.add('https://x.com/a/status/1');
    engine.pending.last
        .completeError(DownloadException('Pide sesión', needsSession: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cola'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Firefox'));
    await tester.pump(const Duration(seconds: 1));
    expect(engine.tunes.last.cookies, 'firefox');
    engine.pending.last.complete(null);
    await tester.pump(const Duration(seconds: 1));
  });

  test('solo acepta el archivo de su sistema, con huella y de su página', () {
    const page = 'https://github.com/itlsz/Vertiz/releases/download/v9.0.0/';
    final hash = 'a' * 64;
    Map<String, dynamic> release(String url, String? digest) => {
          'assets': [
            {
              'name': 'Vertiz-mac.zip',
              'browser_download_url': url,
              'digest': digest,
            }
          ]
        };
    final good = release('${page}Vertiz-mac.zip', 'sha256:$hash');
    expect(findPackage(good, system: 'macos')?.sha256, hash);
    expect(findPackage(good, system: 'windows'), isNull);
    expect(findPackage(release('${page}Vertiz-mac.zip', null), system: 'macos'),
        isNull);
    expect(
        findPackage(release('https://x.co/Vertiz-mac.zip', 'sha256:$hash'),
            system: 'macos'),
        isNull);
  });

  test('no se actualiza con descargas en curso', () async {
    final engine = FakeDownloader();
    final state = AppState(downloader: engine)..add('https://x.co/1');
    var asked = 0;
    Future<void> install(void Function(double) onProgress) async {
      asked++;
      onProgress(0.4);
      expect(state.appProgress, 0.4);
      // Lo que se añada mientras tanto espera.
      state.add('https://x.co/2');
      expect(engine.pending, hasLength(1));
      throw UpdateException('sin internet');
    }

    expect(await state.updateApp(install: install), contains('en curso'));
    engine.pending.single.complete('/a.mp4');
    await pumpEventQueue();
    expect(await state.updateApp(install: install), 'sin internet');
    expect((asked, state.appProgress, state.updating), (1, null, false));
    expect(engine.pending, hasLength(2));
  });

  testWidgets('ofrece el enlace copiado una sola vez', (tester) async {
    const link = 'https://youtu.be/abc';
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
        const MethodChannel('vertiz/links'), (call) async => 7);
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async =>
        call.method == 'Clipboard.getData' ? {'text': link} : null);
    addTearDown(() => messenger
      ..setMockMethodCallHandler(const MethodChannel('vertiz/links'), null)
      ..setMockMethodCallHandler(SystemChannels.platform, null));

    await tester.pumpWidget(VertizApp(AppState(downloader: FakeDownloader())));
    await tester.pumpAndSettle();
    await tester.tap(find.text('USAR'));
    await tester.pumpAndSettle();
    expect(find.text(link), findsOneWidget);
    expect(find.text('TIENES UN ENLACE COPIADO'), findsNothing);

    // Aunque se vacíe la casilla o se vuelva a la app, ya se usó.
    await tester.enterText(find.byType(TextField).first, '');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('TIENES UN ENLACE COPIADO'), findsNothing);
  });

  testWidgets('soltar un enlace lo pone en la casilla', (tester) async {
    await tester.pumpWidget(VertizApp(AppState(downloader: FakeDownloader())));
    await tester.tap(find.byTooltip('Cola'));
    await tester.pumpAndSettle();
    Links.incoming.value = 'https://x.co/1';
    await tester.pumpAndSettle();
    expect(find.text('https://x.co/1'), findsOneWidget);
    expect(Links.incoming.value, isNull);
  });

  test('la huella de un archivo es la esperada', () async {
    final file = File('${Directory.systemTemp.createTempSync().path}/a.txt')
      ..writeAsStringSync('vertiz');
    addTearDown(() => file.parent.deleteSync(recursive: true));
    expect(await sha256Of(file),
        'ef460a50cc60e270a97dae6578f272be549e28ce021fd58e94c5b6cb3d3e55dd');
  });
}
