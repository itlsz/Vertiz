import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'downloader.dart';

String fileName(String path) => path.split(Platform.pathSeparator).last;

void showInFolder(String path) {
  if (Platform.isWindows) {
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
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            Expanded(child: child),
          ],
        ),
      );
}

class ChoicePicker extends StatelessWidget {
  const ChoicePicker(this.state, {super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final choice in Choice.values)
            ChoiceChip(
              label: Text(choice.label),
              selected: state.choice == choice,
              onSelected: (_) => state.update(choice: choice),
            ),
        ],
      );
}

class DownloadPage extends StatefulWidget {
  const DownloadPage(this.state, {super.key, required this.onAdded});

  final AppState state;
  final VoidCallback onAdded;

  @override
  State<DownloadPage> createState() => _DownloadPageState();
}

class _DownloadPageState extends State<DownloadPage> {
  final _links = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _links.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || !mounted) return;
    _links.text =
        _links.text.isEmpty ? text : '${_links.text.trimRight()}\n$text';
  }

  void _add() {
    if (widget.state.add(_links.text) == 0) {
      setState(() => _error = 'Pega un enlace que empiece por http.');
      return;
    }
    _links.clear();
    widget.onAdded();
  }

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'Descargar',
        child: ListView(
          children: [
            TextField(
              controller: _links,
              minLines: 3,
              maxLines: 8,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: InputDecoration(
                hintText: 'Pega uno o varios enlaces',
                errorText: _error,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            ChoicePicker(widget.state),
            const SizedBox(height: 16),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _paste,
                  icon: const Icon(Icons.content_paste),
                  label: const Text('Pegar'),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.download),
                  label: const Text('Bajar'),
                ),
              ],
            ),
          ],
        ),
      );
}

class QueuePage extends StatelessWidget {
  const QueuePage(this.state, {super.key});

  final AppState state;

  String _detail(Item item) => switch (item.status) {
        Status.waiting => 'En cola',
        Status.running => item.progress == null
            ? 'Preparando…'
            : '${(item.progress! * 100).round()} %',
        Status.done => 'Listo',
        Status.failed => item.error ?? 'Falló',
        Status.cancelled => 'Cancelada',
      };

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'Cola',
        child: state.queue.isEmpty
            ? const Text('No hay descargas en la cola.')
            : ListView(
                children: [
                  for (final item in state.queue)
                    ListTile(
                      title: Text(
                        item.path == null ? item.url : fileName(item.path!),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${item.choice.label} · ${_detail(item)}'),
                          if (item.status == Status.running)
                            LinearProgressIndicator(value: item.progress),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (item.status == Status.failed ||
                              item.status == Status.cancelled)
                            IconButton(
                              tooltip: 'Reintentar',
                              icon: const Icon(Icons.refresh),
                              onPressed: () => state.retry(item),
                            ),
                          IconButton(
                            tooltip: item.status == Status.running
                                ? 'Cancelar'
                                : 'Quitar de la lista',
                            icon: const Icon(Icons.close),
                            onPressed: () => state.remove(item),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
      );
}

class HistoryPage extends StatelessWidget {
  const HistoryPage(this.state, {super.key});

  final AppState state;

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'Historial',
        child: state.history.isEmpty
            ? const Text('Aquí aparecerá lo que descargues.')
            : ListView(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: state.clearHistory,
                      child: const Text('Vaciar la lista (no borra archivos)'),
                    ),
                  ),
                  for (final path in state.history)
                    ListTile(
                      leading: Icon(
                          path.endsWith('.mp3') || path.endsWith('.m4a')
                              ? Icons.music_note
                              : Icons.movie),
                      title: Text(fileName(path)),
                      subtitle:
                          File(path).existsSync() ? null : const Text('Ya no está'),
                      trailing: IconButton(
                        tooltip: 'Mostrar en la carpeta',
                        icon: const Icon(Icons.folder_open),
                        onPressed: () => showInFolder(path),
                      ),
                    ),
                ],
              ),
      );
}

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
      final result = Platform.isWindows
          ? await Process.run('winget', ['upgrade', '--id', 'yt-dlp.yt-dlp', '-e'])
          : await Process.run(
              findTool('brew') ?? 'brew', ['upgrade', 'yt-dlp']);
      message = result.exitCode == 0
          ? 'yt-dlp actualizado.'
          : 'No había una versión nueva, o no se pudo actualizar.';
    } on ProcessException catch (e) {
      message = 'No se pudo actualizar: ${e.message}';
    }
    if (!mounted) return;
    setState(() {
      _updating = false;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'Ajustes',
        child: ListView(
          children: [
            TextField(
              controller: _folder,
              onChanged: (value) => widget.state.update(outputDir: value),
              decoration: const InputDecoration(
                labelText: 'Carpeta de descargas',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Calidad por defecto'),
            const SizedBox(height: 8),
            ChoicePicker(widget.state),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Tema oscuro'),
              value: widget.state.dark,
              onChanged: (value) => widget.state.update(dark: value),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _updating ? null : _updateEngine,
                icon: const Icon(Icons.system_update_alt),
                label: const Text('Actualizar yt-dlp'),
              ),
            ),
            if (_message != null) Text(_message!),
          ],
        ),
      );
}
