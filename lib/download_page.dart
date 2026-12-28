import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'downloader.dart';
import 'glyphs.dart';
import 'ticket.dart';
import 'board.dart';

class DownloadPage extends StatefulWidget {
  const DownloadPage(this.state, {super.key});

  final AppState state;

  @override
  State<DownloadPage> createState() => _DownloadPageState();
}

class _DownloadPageState extends State<DownloadPage> {
  final _links = TextEditingController();
  final _from = TextEditingController();
  final _to = TextEditingController();
  MediaInfo? _info;
  final _selected = <String>{};
  bool _playlist = false;
  bool _loading = false;
  Timer? _timer;
  int _request = 0;
  String? _error;

  @override
  void dispose() {
    _timer?.cancel();
    _links.dispose();
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  /// Si cambian los enlaces, la vista previa anterior ya no sirve. Con un
  /// solo enlace se consulta sola, tras una pausa para no hacerlo por tecla.
  void _reset() {
    _timer?.cancel();
    _request++;
    setState(() {
      _info = null;
      _error = null;
      _loading = false;
    });
    if (extractUrls(_links.text).length == 1) {
      _timer = Timer(const Duration(milliseconds: 700), _preview);
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || !mounted) return;
    _links.text =
        _links.text.isEmpty ? text : '${_links.text.trimRight()}\n$text';
    _reset();
  }

  Future<void> _preview() async {
    _timer?.cancel();
    final request = ++_request;
    final urls = extractUrls(_links.text);
    if (urls.length != 1) {
      setState(() => _error = 'Para ver los datos, deja un solo enlace.');
      return;
    }
    setState(() {
      _loading = true;
      _info = null;
      _error = null;
    });
    MediaInfo? info;
    String? error;
    try {
      info = await widget.state.downloader
          .probe(urls.single, playlist: _playlist);
    } on DownloadException catch (e) {
      error = e.message;
    } on IOException catch (e) {
      error = '$e';
    }
    // El enlace pudo cambiar mientras se consultaba.
    if (!mounted || request != _request) return;
    setState(() {
      _loading = false;
      _info = info;
      _error = error;
      _selected
        ..clear()
        ..addAll(info?.entries.map((entry) => entry.url) ?? const []);
      final choice = widget.state.choice;
      if (info != null && !info.offers(choice)) {
        // La calidad de siempre no está: se marca la mayor que sí.
        widget.state.update(
            choice: Choice.values
                .firstWhere((c) => c.height != null && info!.offers(c),
                    orElse: () => Choice.best));
      }
    });
  }

  /// El tramo pedido, null si no hay; lanza si está mal escrito.
  Section? _section() {
    if (_from.text.trim().isEmpty && _to.text.trim().isEmpty) return null;
    final start = _from.text.trim().isEmpty ? 0 : parseTime(_from.text);
    final end = _to.text.trim().isEmpty ? null : parseTime(_to.text);
    if (start == null ||
        (_to.text.trim().isNotEmpty && (end == null || end <= start))) {
      throw const FormatException(
          'Revisa el recorte. Usa por ejemplo 1:20 y 2:05.');
    }
    return Section(start, end);
  }

  void _add() {
    final Section? section;
    try {
      section = _section();
    } on FormatException catch (e) {
      setState(() => _error = e.message);
      return;
    }
    final entries = _info?.entries ?? const <Entry>[];
    final text = entries.isEmpty ? _links.text : _selected.join('\n');
    if (widget.state.add(text, section: section) == 0) {
      setState(() => _error = entries.isEmpty
          ? 'Pega un enlace que empiece por http.'
          : 'Marca al menos un video de la lista.');
      return;
    }
    _links.clear();
    _from.clear();
    _to.clear();
    _reset();
  }

  void _choose(Choice choice) => widget.state.update(choice: choice);

  static String _kind(Choice choice) => switch (choice) {
        Choice.best => 'La mayor',
        Choice.p2160 => 'Ultra',
        Choice.p1440 => 'Muy alta',
        Choice.p1080 => 'Full HD',
        Choice.p720 => 'HD',
        Choice.p480 => 'Normal',
        Choice.p360 => 'Ligero',
        Choice.p240 || Choice.p144 => 'Mínimo',
        Choice.mp3 => 'En todas partes',
        Choice.m4a => 'Original',
      };

  Widget _board(Item? running) {
    final info = _info;
    final current = widget.state.choice;
    // Sin datos aún, se muestran las calidades más comunes.
    const common = [
      Choice.best,
      Choice.p1080,
      Choice.p720,
      Choice.p480,
      Choice.p360,
    ];
    String size(Choice choice) {
      final bytes = info?.sizeFor(choice);
      return bytes == null ? '' : '${(bytes / 1048576).ceil()} MB';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
      decoration: BoxDecoration(
        color: night,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: FlapText(
              running == null
                  ? 'Salidas'
                  : 'Bajando ${((running.progress ?? 0) * 100).round()}%',
              color: amber,
              size: 24,
            ),
          ),
          if (running != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(
                  value: running.progress, color: amber),
            ),
          const SizedBox(height: 12),
          for (final choice in Choice.values)
            if (choice.isAudio == current.isAudio &&
                (current.isAudio ||
                    (info?.offers(choice) ?? common.contains(choice)) ||
                    (info == null && current == choice)))
              Ticket(
                label: choice == Choice.best ? 'Mejor' : choice.label,
                detail: [_kind(choice), if (size(choice) != '') size(choice)]
                    .join(' · '),
                selected: current == choice,
                onTap: () => _choose(choice),
              ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    final audio = widget.state.choice.isAudio;
    final color = audio ? sky : amber;
    final running = widget.state.queue
        .where((item) => item.status == Status.running)
        .firstOrNull;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(
          controller: _links,
          minLines: 1,
          maxLines: 4,
          onChanged: (_) => _reset(),
          decoration: InputDecoration(
            hintText: 'Pega uno o varios enlaces',
            filled: true,
            fillColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.05),
            suffixIcon: IconButton(
              tooltip: 'Pegar',
              icon: const Glyph(Mark.paste),
              onPressed: _paste,
            ),
          ),
        ),
        if (_loading) ...const [
          SizedBox(height: 8),
          Text('Cargando las calidades de este enlace…'),
          LinearProgressIndicator(),
        ],
        if (info != null) _card(info),
        const SizedBox(height: 16),
        _board(_links.text.isEmpty ? running : null),
        const SizedBox(height: 16),
        Perforated(
          child: SegmentedButton<bool>(
            expandedInsets: EdgeInsets.zero,
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: ivory,
              selectedForegroundColor: night,
              side: BorderSide.none,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(7)),
            ),
            segments: const [
              ButtonSegment(value: false, label: Text('VIDEO')),
              ButtonSegment(value: true, label: Text('AUDIO')),
            ],
            selected: {audio},
            onSelectionChanged: (value) =>
                _choose(value.first ? Choice.mp3 : Choice.p1080),
          ),
        ),
        const SizedBox(height: 12),
        TicketButton(label: 'SACAR BOLETO', color: color, onTap: _add),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ),
                if (extractUrls(_links.text).length == 1)
                  TextButton(
                      onPressed: _preview, child: const Text('Reintentar')),
              ],
            ),
          ),
        const SizedBox(height: 12),
        _stubCard(
          color: ivory,
          child: SwitchListTile(
            secondary: const Glyph(Mark.list, color: night),
            title: const Text('Lista completa',
                style: TextStyle(color: night, fontWeight: FontWeight.bold)),
            activeTrackColor: night,
            value: _playlist,
            onChanged: (value) {
              _playlist = value;
              _reset();
            },
          ),
        ),
        const SizedBox(height: 8),
        _stubCard(
          color: amber,
          child: ExpansionTile(
            leading: const Glyph(Mark.cut, color: night),
            trailing: const Glyph(Mark.open, color: night),
            title: const Text('Recortar',
                style: TextStyle(fontWeight: FontWeight.bold)),
            textColor: night,
            collapsedTextColor: night,
            iconColor: night,
            collapsedIconColor: night,
            shape: const Border(),
            collapsedShape: const Border(),
            // Lo escrito no se pierde al plegar.
            maintainState: true,
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [
              Row(
                children: [
                  Expanded(child: _time(_from, 'desde')),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Glyph(Mark.to, color: night),
                  ),
                  Expanded(child: _time(_to, 'hasta')),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stubCard({required Color color, required Widget child}) => Material(
        color: color,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: child,
      );

  Widget _time(TextEditingController controller, String hint) => TextField(
        controller: controller,
        textAlign: TextAlign.center,
        cursorColor: amber,
        style: const TextStyle(
            color: amber, fontSize: 18, fontWeight: FontWeight.bold),
        decoration: InputDecoration(
          hintText: '$hint m:ss',
          hintStyle: const TextStyle(color: Colors.white54, fontSize: 14),
          filled: true,
          fillColor: night,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
        ),
      );

  Widget _card(MediaInfo info) {
    final details = [
      if (info.uploader != null) info.uploader!,
      if (info.duration != null) formatTime(info.duration!),
      if (info.entries.isNotEmpty)
        '${_selected.length} de ${info.entries.length} videos',
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: Column(
        children: [
          ListTile(
            leading: info.thumbnail == null
                ? const Glyph(Mark.video)
                : Image.network(
                    info.thumbnail!,
                    width: 96,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Glyph(Mark.video),
                  ),
            title: Text(info.title),
            subtitle: Text(details),
          ),
          if (info.entries.isNotEmpty)
            SizedBox(
              height: 240,
              child: ListView.builder(
                itemCount: info.entries.length,
                itemBuilder: (context, i) {
                  final entry = info.entries[i];
                  return CheckboxListTile(
                    dense: true,
                    title: Text(entry.title),
                    value: _selected.contains(entry.url),
                    onChanged: (value) => setState(() => value == true
                        ? _selected.add(entry.url)
                        : _selected.remove(entry.url)),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

