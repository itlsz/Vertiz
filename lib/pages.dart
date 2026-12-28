import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'android.dart';
import 'app_state.dart';
import 'board.dart';
import 'downloader.dart';
import 'glyphs.dart';
import 'session_picker.dart';
import 'sources.dart';
import 'ticket.dart';
import 'update.dart';

String fileName(String path) => path.split(Platform.pathSeparator).last;

bool isAudioFile(String path) => Choice.values
    .any((choice) => choice.isAudio && path.endsWith('.${choice.name}'));

void showInFolder(String path) {
  if (Platform.isAndroid) {
    Android.open(path);
  } else if (Platform.isWindows) {
    Process.run('explorer.exe', ['/select,', path]);
  } else if (Platform.isMacOS) {
    Process.run('open', ['-R', path]);
  }
}

/// Título y contenido, igual en las cuatro pantallas.
class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: FlapText(title, color: gold, size: 22),
            ),
            const SizedBox(height: 16),
            Expanded(child: child),
          ],
        ),
      );
}

/// Caja negra del mostrador y de los andenes; su texto siempre es claro.
class _Panel extends StatelessWidget {
  const _Panel({this.title, required this.child});

  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: night,
          borderRadius: BorderRadius.circular(10),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: cream),
            child: IconTheme(
              data: IconThemeData(color: cream, size: 20),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (title != null) ...[
                      Text(title!,
                          style: TextStyle(
                              color: cream.withValues(alpha: 0.6),
                              fontSize: 12)),
                      const SizedBox(height: 8),
                    ],
                    child,
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// La cola, como los andenes de una estación.
class QueuePage extends StatelessWidget {
  const QueuePage(this.state, {super.key});

  final AppState state;

  String _status(Item item) => switch (item.status) {
        Status.waiting => 'Espera',
        Status.running => item.progress == null
            ? 'Listando'
            : '${(item.progress! * 100).round()} %',
        Status.done => 'Llegó',
        Status.failed => 'Falló',
        Status.cancelled => 'Cancelada',
      };

  Color _color(Item item) => switch (item.status) {
        Status.running => gold,
        Status.done => Color(light ? 0xFF1C6B1C : 0xFF7DDC7D),
        Status.failed => Color(light ? 0xFFB3200F : 0xFFFF6B5A),
        _ => cream,
      };

  Widget _platform(int number, Item item) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                FlapText(item.status == Status.failed ? '!' : '$number',
                    color: gold, size: 15, cells: 2),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.path == null ? item.title ?? item.url : fileName(item.path!),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        item.error ?? item.choice.label,
                        // Un error se lee entero: dice qué hacer.
                        maxLines: item.error == null ? 2 : 6,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: cream.withValues(alpha: 0.6), fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(_status(item).toUpperCase(),
                    style: TextStyle(
                        color: _color(item), fontWeight: FontWeight.bold)),
                if (item.status == Status.failed ||
                    item.status == Status.cancelled)
                  IconButton(
                    tooltip: 'Reintentar',
                    color: cream,
                    icon: const Glyph(Mark.retry),
                    onPressed: () => state.retry(item),
                  ),
                IconButton(
                  tooltip: item.status == Status.running
                      ? 'Cancelar'
                      : 'Quitar de la lista',
                  color: cream,
                  icon: const Glyph(Mark.close),
                  onPressed: () => state.remove(item),
                ),
              ],
            ),
            if (item.needsSession &&
                item.status == Status.failed &&
                !Platform.isAndroid)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SessionPicker(
                      onPick: ({cookies = '', cookieFile = ''}) =>
                          state.retryWithSession(item,
                              cookies: cookies, cookieFile: cookieFile),
                    ),
                    Text(
                      isInstagram(item.url)
                          ? 'Al elegir se reintenta. Tu sesión se lee en este '
                              'equipo y solo se usa con Instagram.'
                          : 'Al elegir se reintenta y queda en el cajón Red.',
                      style: TextStyle(
                          color: cream.withValues(alpha: 0.6), fontSize: 12),
                    ),
                  ],
                ),
              ),
            if (item.status == Status.running)
              LinearProgressIndicator(value: item.progress, color: amber),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'Cola',
        child: ListView(
          children: [
            _Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (state.queue.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 16),
                      child: Text('No hay descargas en la cola.'),
                    ),
                  for (final (i, item) in state.queue.indexed)
                    _platform(i + 1, item),
                ],
              ),
            ),
          ],
        ),
      );
}

/// El historial, como un muro de boletos con su miniatura.
class HistoryPage extends StatelessWidget {
  const HistoryPage(this.state, {super.key});

  final AppState state;

  Widget _picture(String path) {
    final audio = isAudioFile(path);
    final placeholder = ColoredBox(
      color: tile,
      child: Center(
        child: Glyph(audio ? Mark.audio : Mark.video,
            size: 36, color: audio ? blue : gold),
      ),
    );
    final url = state.thumbnails[path];
    return url == null
        ? placeholder
        : Image.network(url,
            fit: BoxFit.cover, errorBuilder: (_, _, _) => placeholder);
  }

  Widget _ticket(String path) {
    final exists = File(path).existsSync();
    return Tooltip(
      message:
          '${fileName(path)}\n${Platform.isAndroid ? 'Abrir' : 'Mostrar en la carpeta'}',
      child: Material(
        color: ivory,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showInFolder(path),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _picture(path)),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  exists ? fileName(path) : 'Ya no está · ${fileName(path)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: ink, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'Historial',
        child: state.history.isEmpty
            ? const Text('Aquí aparecerá lo que descargues.')
            : Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: state.clearHistory,
                      child: const Text('Vaciar la lista (no borra archivos)'),
                    ),
                  ),
                  Expanded(
                    child: GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 200,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 1.15,
                      ),
                      itemCount: state.history.length,
                      itemBuilder: (context, i) => _ticket(state.history[i]),
                    ),
                  ),
                ],
              ),
      );
}

/// Los ajustes, como el mostrador de la estación.
class SettingsPage extends StatefulWidget {
  const SettingsPage(this.state, {super.key});

  final AppState state;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final _folder = TextEditingController(text: widget.state.outputDir);
  String? _message;
  bool _updating = false;

  /// De menor a mayor, para la perilla.
  static const _qualities = [
    Choice.p144,
    Choice.p240,
    Choice.p360,
    Choice.p480,
    Choice.p720,
    Choice.p1080,
    Choice.p1440,
    Choice.p2160,
    Choice.best,
  ];

  @override
  void dispose() {
    _folder.dispose();
    super.dispose();
  }

  Future<void> _updateEngine() async {
    setState(() {
      _updating = true;
      _message = 'Actualizando yt-dlp…';
    });
    String message;
    try {
      if (Platform.isAndroid) {
        final updated = await Android.update();
        if (!mounted) return;
        setState(() {
          _updating = false;
          _message = updated ? 'yt-dlp actualizado.' : 'Ya estaba al día.';
        });
        return;
      }
      final result = Platform.isWindows
          ? await Process.run('winget', ['upgrade', '--id', 'yt-dlp.yt-dlp', '-e'])
          : await Process.run(
              findTool('brew') ?? 'brew', ['upgrade', 'yt-dlp']);
      message = result.exitCode == 0
          ? 'yt-dlp actualizado.'
          : 'No había una versión nueva, o no se pudo actualizar.';
    } on PlatformException catch (e) {
      message = 'No se pudo actualizar: ${e.message}';
    } on ProcessException catch (e) {
      message = 'No se pudo actualizar: ${e.message}';
    }
    if (!mounted) return;
    setState(() {
      _updating = false;
      _message = message;
    });
  }

  /// Qué versión es esta y, si hay otra, el botón para ir por ella.
  Widget _version() {
    final latest = widget.state.newVersion;
    return _Panel(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Versión $appVersion'),
                if (latest != null)
                  Text('Hay una nueva: $latest',
                      style:
                          TextStyle(color: gold, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          if (latest != null)
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: amber, foregroundColor: ink),
              onPressed: openReleases,
              child: const Text('Actualizar'),
            ),
        ],
      ),
    );
  }

  Widget _quality() {
    final state = widget.state;
    if (state.choice == Choice.photos) {
      return const _Panel(
        title: 'CALIDAD DE SIEMPRE',
        child: Text('Las fotos se bajan en su tamaño original.'),
      );
    }
    if (state.choice.isAudio) {
      return _Panel(
        title: 'FORMATO DE SIEMPRE',
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final choice in Choice.values.where((c) => c.isAudio))
              Padding(
                padding: EdgeInsets.zero,
                child: ChoiceChip(
                  label: Text(choice.label),
                  selected: state.choice == choice,
                  showCheckmark: false,
                  selectedColor: amber,
                  backgroundColor: tile,
                  labelStyle: TextStyle(
                      color: state.choice == choice ? ink : cream),
                  onSelected: (_) => state.update(choice: choice),
                ),
              ),
          ],
        ),
      );
    }
    return _Panel(
      title: 'CALIDAD DE SIEMPRE',
      child: Column(
        children: [
          Text(
            state.choice == Choice.best ? 'Mejor' : state.choice.label,
            style: TextStyle(
                color: gold, fontSize: 30, fontWeight: FontWeight.bold),
          ),
          Slider(
            value: _qualities.indexOf(state.choice).toDouble(),
            max: _qualities.length - 1,
            divisions: _qualities.length - 1,
            activeColor: amber,
            inactiveColor: tile,
            thumbColor: ivory,
            onChanged: (value) =>
                state.update(choice: _qualities[value.round()]),
          ),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text('144p'), Text('Mejor')],
          ),
        ],
      ),
    );
  }

  Widget _switch(String label, bool value, ValueChanged<bool> onChanged) =>
      _Panel(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            Switch(
              value: value,
              activeThumbColor: ink,
              activeTrackColor: amber,
              onChanged: onChanged,
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return PageFrame(
      title: 'Ajustes',
      child: ListView(
        children: [
          _version(),
          _quality(),
          Row(
            children: [
              Expanded(
                child: _switch(
                  'VIDEO',
                  !state.choice.isAudio,
                  (video) => state.update(
                      choice: video ? Choice.p1080 : Choice.mp3),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _switch(
                    'OSCURO', state.dark, (dark) => state.update(dark: dark)),
              ),
            ],
          ),
          _Panel(
            title: 'GUARDAR EN',
            child: TextField(
              controller: _folder,
              onChanged: (value) => state.update(outputDir: value),
              style: TextStyle(color: cream),
              cursorColor: amber,
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
              ),
            ),
          ),
          Perforated(
            child: TextButton.icon(
              onPressed: _updating ? null : _updateEngine,
              icon: const Glyph(Mark.retry),
              label: const Text('Actualizar yt-dlp'),
            ),
          ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_message!),
            ),
        ],
      ),
    );
  }
}
