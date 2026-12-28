import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vertiz/app_state.dart';
import 'package:vertiz/downloader.dart';
import 'package:vertiz/sources.dart';
import 'package:vertiz/main.dart';

/// Motor de mentira: cada descarga termina cuando la prueba lo decide.
class FakeDownloader extends Downloader {
  final pending = <Completer<String?>>[];

  @override
  Future<String?> download(String url, Choice choice, String outputDir,
      void Function(double) onProgress,
      {Section? section,
      Set<Extra> extras = const {},
      Tune tune = const Tune(),
      void Function(String)? onThumbnail,
      void Function(String)? onTitle}) {
    final completer = Completer<String?>();
    pending.add(completer);
    return completer.future;
  }

  @override
  void cancel() => pending.last.complete(null);

  @override
  Future<MediaInfo> probe(String url,
          {bool playlist = false, Tune tune = const Tune()}) async =>
      const MediaInfo(title: 'Video de prueba', heights: {720: null});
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
    final state = AppState(downloader: engine);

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
    expect(parseGalleryFile('# C:/a.jpg'), 'C:/a.jpg');
  });
}
