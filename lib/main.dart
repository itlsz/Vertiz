import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'board.dart';
import 'glyphs.dart';
import 'download_page.dart';
import 'pages.dart';

void main() => runApp(VertizApp(AppState(file: AppState.defaultFile())));

class VertizApp extends StatefulWidget {
  const VertizApp(this.state, {super.key});

  final AppState state;

  @override
  State<VertizApp> createState() => _VertizAppState();
}

class _VertizAppState extends State<VertizApp> {
  int _page = 0;

  static const _sections = [
    (Mark.departures, 'Salidas'),
    (Mark.queue, 'Cola'),
    (Mark.history, 'Historial'),
    (Mark.settings, 'Ajustes'),
  ];

  ThemeData _theme(bool dark) {
    final background = dark ? const Color(0xFF1A1A1A) : cream;
    final foreground = dark ? cream : night;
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
                  0 => DownloadPage(state),
                  1 => QueuePage(state),
                  2 => HistoryPage(state),
                  _ => SettingsPage(state),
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
                                    const BoxConstraints(maxWidth: 620),
                                child: page,
                              ),
                            ),
                          ),
                          if (box.maxWidth >= 900 && _page == 0)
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
    final buttons = [
      for (final (i, (icon, label)) in _sections.indexed)
        IconButton(
          tooltip: label,
          color: cream,
          isSelected: _page == i,
          style: IconButton.styleFrom(
            backgroundColor: _page == i ? amber : null,
            foregroundColor: _page == i ? night : cream,
          ),
          onPressed: () => setState(() => _page = i),
          icon: Badge(
            isLabelVisible: i == 1 && pending > 0,
            label: Text('$pending'),
            child: Glyph(icon),
          ),
        ),
    ];
    const name = FlapText('Vertiz', color: amber, size: 30);
    return Container(
      color: night,
      width: vertical ? 76 : null,
      padding: const EdgeInsets.all(12),
      child: vertical
          ? Column(
              children: [
                ...buttons,
                const Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: RotatedBox(quarterTurns: 3, child: name),
                  ),
                ),
              ],
            )
          : Row(children: [
              const Expanded(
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
      child: active.isEmpty && state.history.isEmpty
          ? const Text('Aquí se anunciará cada descarga.')
          : ListView(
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
                    color: amber,
                    onTap: () => setState(() => _page = 1),
                  ),
                for (final path in state.history.take(18))
                  BoardRow(
                    title: fileName(path),
                    status: 'Listo',
                    cells: 6,
                    color: path.endsWith('.mp3') || path.endsWith('.m4a')
                        ? sky
                        : cream,
                    onTap: () => showInFolder(path),
                  ),
              ],
            ),
    );
  }
}
