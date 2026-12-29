import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'android.dart';
import 'app_state.dart';
import 'board.dart';
import 'glyphs.dart';
import 'links.dart';
import 'manual_page.dart';
import 'download_page.dart';
import 'pages.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Links.listen();
  if (Platform.isAndroid) await Android.start();
  final state = AppState(file: AppState.defaultFile())..checkEngine();
  runApp(VertizApp(state));
  // Sin esperar: la app abre igual aunque no haya internet.
  unawaited(state.checkUpdates());
}

class VertizApp extends StatefulWidget {
  const VertizApp(this.state, {super.key});

  final AppState state;

  @override
  State<VertizApp> createState() => _VertizAppState();
}

class _VertizAppState extends State<VertizApp> {
  int _page = 0;

  /// Girar la pantalla cambia el diseño: sin esto se perdería el enlace puesto.
  final _download = GlobalKey();
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: () {
      if (widget.state.missing.isNotEmpty) widget.state.checkEngine();
    });
    Links.incoming.addListener(_onIncoming);
  }

  @override
  void dispose() {
    _life.dispose();
    Links.incoming.removeListener(_onIncoming);
    super.dispose();
  }

  /// Al compartir o soltar un enlace en Vertiz se vuelve a la pantalla principal.
  void _onIncoming() {
    if (Links.incoming.value != null) setState(() => _page = 0);
  }

  static const _queue = 1, _settings = 3;
  static const _sections = [
    (Mark.departures, 'Salidas'),
    (Mark.queue, 'Cola'),
    (Mark.history, 'Historial'),
    (Mark.settings, 'Ajustes'),
    (Mark.manual, 'Manual'),
  ];

  ThemeData _theme(bool dark) {
    light = !dark;
    final background = ground;
    final foreground = cream;
    return ThemeData(
      brightness: dark ? Brightness.dark : Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: amber,
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: foreground,
        onPrimary: background,
        secondaryContainer: foreground,
        onSecondaryContainer: background,
        surface: background,
        onSurface: foreground,
      ),
      scaffoldBackgroundColor: background,
      fontFamily: 'Consolas',
      fontFamilyFallback: const ['Menlo', 'monospace'],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => MaterialApp(
        title: 'Vertiz',
        debugShowCheckedModeBanner: false,
        theme: _theme(state.dark),
        home: Scaffold(
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth >= 640;
                final page = switch (_page) {
                  0 => DownloadPage(state, key: _download),
                  _queue => QueuePage(state),
                  2 => HistoryPage(state),
                  _settings => SettingsPage(state),
                  _ => const ManualPage(),
                };
                return wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _brand(true),
                          Expanded(
                            child: Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 960),
                                child: page,
                              ),
                            ),
                          ),
                          if (box.maxWidth >= 1200 &&
                              _page == 0 &&
                              state.queue.any(
                                  (item) => item.status != Status.done))
                            SizedBox(width: 270, child: _side()),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [_brand(false), Expanded(child: page)],
                      );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// La franja negra con el nombre y las secciones.
  Widget _brand(bool vertical) {
    final pending = widget.state.queue
        .where((item) =>
            item.status == Status.waiting || item.status == Status.running)
        .length;
    final update = widget.state.hasNews;
    final buttons = [
      for (final (i, (icon, label)) in _sections.indexed)
        IconButton(
          tooltip: i == _settings && update
              ? '$label: hay una versión nueva'
              : label,
          color: cream,
          isSelected: _page == i,
          style: IconButton.styleFrom(
            backgroundColor: _page == i ? amber : null,
            foregroundColor: _page == i ? ink : cream,
          ),
          onPressed: () => setState(() => _page = i),
          icon: Badge(
            isLabelVisible:
                (i == _queue && pending > 0) || (i == _settings && update),
            // En Ajustes es solo un punto: hay una versión nueva.
            label: i == _queue ? Text('$pending') : null,
            backgroundColor: laser,
            textColor: Colors.white,
            child: Glyph(icon),
          ),
        ),
    ];
    final name = FlapText('Vertiz', color: gold, size: 30);
    return Container(
      color: night,
      width: vertical ? 76 : null,
      padding: const EdgeInsets.all(12),
      child: vertical
          ? Column(
              children: [
                ...buttons,
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: RotatedBox(quarterTurns: 3, child: name),
                  ),
                ),
              ],
            )
          : Row(children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: name,
                ),
              ),
              ...buttons,
            ]),
    );
  }

  /// El tablero del lado: lo que está en curso y lo último descargado.
  Widget _side() {
    final state = widget.state;
    final active =
        state.queue.where((item) => item.status != Status.done).toList();
    return PageFrame(
      title: 'Tablero',
      child: ListView(
              children: [
                for (final item in active)
                  BoardRow(
                    title: item.url.replaceFirst(RegExp('https?://(www\\.)?'), ''),
                    status: switch (item.status) {
                      Status.running =>
                        '${((item.progress ?? 0) * 100).round()} %',
                      Status.failed => 'Falló',
                      Status.cancelled => 'Fuera',
                      _ => 'Espera',
                    },
                    cells: 6,
                    color: gold,
                    onTap: () => setState(() => _page = 1),
                  ),
              ],
            ),
    );
  }
}
