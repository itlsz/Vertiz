import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:vertiz/app_state.dart';
import 'package:vertiz/downloader.dart';
import 'package:vertiz/main.dart';

/// Motor de mentira: cada descarga termina cuando la prueba lo decide.
class FakeDownloader extends Downloader {
  final pending = <Completer<String?>>[];

  @override
  Future<String?> download(String url, Choice choice, String outputDir,
      void Function(double) onProgress) {
    final completer = Completer<String?>();
    pending.add(completer);
    return completer.future;
  }

  @override
  void cancel() => pending.last.complete(null);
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

  test('lee el avance y la ruta del archivo', () {
    expect(parseProgress('VZP| 42.5%'), closeTo(0.425, 1e-9));
    expect(parseProgress('VZP|N/A'), isNull);
    expect(parseFile(r'VZF|C:\a\b c.mp4'), r'C:\a\b c.mp4');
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

  testWidgets('avisa si no hay un enlace', (tester) async {
    await tester.pumpWidget(VertizApp(AppState(downloader: FakeDownloader())));
    await tester.tap(find.text('Bajar'));
    await tester.pump();
    expect(find.text('Pega un enlace que empiece por http.'), findsOneWidget);
  });
}
