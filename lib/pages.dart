import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'android.dart';
import 'app_state.dart';
import 'board.dart';
import 'downloader.dart';
import 'engine.dart';
import 'glyphs.dart';
import 'session_picker.dart';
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
            ? 'Preparando'
            : '${(item.progress! * 100).round()} %',
        Status.done => 'Lista',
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
            if (item.needsSession && item.status == Status.failed)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 40),
                child: SessionHelp(item.url,
                    onPick: ({cookies = '', cookieFile = ''}) => state
                      ..useSession(item.url,
                          cookies: cookies, cookieFile: cookieFile)
                      ..retry(item)),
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
                      child: Text('Tus descargas aparecerán aquí.'),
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
                  exists ? fileName(path) : 'Archivo no encontrado · ${fileName(path)}',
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
  String? _message;

  static const _badFolder =
      'Vertiz no puede guardar en esa carpeta. Elige otra, por ejemplo Descargas.';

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

  Future<void> _updateEngine() async {
    setState(() => _message = 'Buscando actualizaciones…');
    final message = await widget.state.updateEngine();
    if (mounted) setState(() => _message = message);
  }

  Future<void> _pickFolder() async {
    String? message;
    try {
      final folder = await getDirectoryPath();
      if (folder == null) return;
      // Se prueba antes: Android, por ejemplo, no deja escribir en cualquiera.
      File([folder, '.vertiz.tmp'].join(Platform.pathSeparator))
        ..createSync()
        ..deleteSync();
      widget.state.update(outputDir: folder);
    } on IOException {
      message = _badFolder;
    } on PlatformException {
      message = _badFolder;
    }
    if (mounted) setState(() => _message = message);
  }

  /// Una fila con lo que hay, la novedad si existe y su botón.
  Widget _row(String text, {String? news, String? action, VoidCallback? onTap}) =>
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text),
                if (news != null)
                  Text(news,
                      style:
                          TextStyle(color: gold, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          if (action != null) ...[
            const SizedBox(width: 10),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: amber, foregroundColor: ink),
              onPressed: onTap,
              child: Text(action),
            ),
          ],
        ],
      );

  /// Si no se pudo desde aquí, el botón lleva a la página de descargas.
  bool _byHand = false;

  Future<void> _updateApp() async {
    if (_byHand) return openPage(releasesPage);
    setState(() => _message = null);
    final error = await widget.state.updateApp();
    if (!mounted) return;
    setState(() {
      _byHand = error != null && widget.state.queue
          .every((item) => item.status != Status.running);
      _message = error ?? 'Confirma la instalación en el aviso de Android.';
    });
  }

  Widget _version() {
    final latest = widget.state.newVersion;
    final progress = widget.state.appProgress;
    return _Panel(
      title: 'VERTIZ',
      child: _row(
        'Versión $appVersion',
        news: latest == null ? null : 'Nueva versión disponible: $latest',
        action: latest == null
            ? null
            : progress != null
                ? 'Bajando ${(progress * 100).round()}%'
                : _byHand
                    ? 'Abrir página'
                    : 'Actualizar',
        onTap: widget.state.updating ? null : _updateApp,
      ),
    );
  }

  Future<void> _installEngine() async {
    if (widget.state.needsInstaller) return openPage(installerPage);
    setState(() => _message = 'Instalando. Puede tardar unos minutos.');
    final error = await widget.state.installEngine();
    if (mounted) setState(() => _message = error ?? 'El motor está completo.');
  }

  Widget _engine() {
    final state = widget.state;
    final updates = state.engineUpdates;
    if (state.missing.isNotEmpty) {
      return _Panel(
        title: 'MOTOR',
        child: _row(
          enginePrograms.join(', '),
          news: 'Falta: ${state.missing.join(', ')}',
          action: state.needsInstaller ? 'Bajar $installer' : 'Instalar',
          onTap: state.updating ? null : _installEngine,
        ),
      );
    }
    return _Panel(
      title: 'MOTOR',
      child: _row(
        enginePrograms.join(', '),
        news: updates.isEmpty ? null : 'Actualización disponible: ${updates.join(', ')}',
        action: updates.isEmpty ? 'Buscar' : 'Actualizar',
        onTap: state.updating ? null : _updateEngine,
      ),
    );
  }

  Widget _quality() {
    final state = widget.state;
    return _Panel(
      title: 'CALIDAD DE VIDEO',
      child: Column(
        children: [
          Text(
            state.video == Choice.best ? 'Mejor' : state.video.label,
            style: TextStyle(
                color: gold, fontSize: 30, fontWeight: FontWeight.bold),
          ),
          Slider(
            value: _qualities.indexOf(state.video).toDouble(),
            max: _qualities.length - 1,
            divisions: _qualities.length - 1,
            activeColor: amber,
            inactiveColor: tile,
            thumbColor: ivory,
            onChanged: (value) => state.prefer(_qualities[value.round()]),
          ),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text('144p'), Text('Mejor')],
          ),
        ],
      ),
    );
  }

  Widget _format() {
    final state = widget.state;
    return _Panel(
      title: 'FORMATO DE AUDIO',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final choice in Choice.values.where((c) => c.isAudio))
            _chip(choice.label, state.audio == choice,
                () => state.prefer(choice)),
        ],
      ),
    );
  }

  Widget _together() {
    final state = widget.state;
    return _Panel(
      title: 'DESCARGAS A LA VEZ',
      child: Wrap(
        spacing: 8,
        children: [
          for (final count in const [1, 2, 3])
            _chip('$count', state.parallel == count,
                () => state.runTogether(count)),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: amber,
        backgroundColor: tile,
        labelStyle: TextStyle(color: selected ? ink : cream),
        onSelected: (_) => onTap(),
      );

  Widget _instagram() {
    final state = widget.state;
    return _Panel(
      title: 'INSTAGRAM',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(state.instagram.hasSession
              ? 'Sesión activa'
              : 'Entra con tu cuenta para descargar historias y contenido de '
                  'cuentas privadas que sigues.'),
          const SizedBox(height: 8),
          InstagramPicker(tune: state.instagram, onPick: state.useInstagram),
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
          _format(),
          _together(),
          _switch('EMPEZAR EN VIDEO', !state.usual.isAudio,
              (video) => state.choose(video ? state.video : state.audio)),
          _switch(
              'TEMA OSCURO', state.dark, (dark) => state.update(dark: dark)),
          _Panel(
            title: 'GUARDAR EN',
            child: _row(state.outputDir, action: 'Cambiar', onTap: _pickFolder),
          ),
          _instagram(),
          _engine(),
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
