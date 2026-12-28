import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'board.dart';
import 'downloader.dart';
import 'glyphs.dart';
import 'ticket.dart';

/// Dónde está abierta la cuenta: un navegador o un archivo de cookies.
class SessionPicker extends StatelessWidget {
  const SessionPicker({
    super.key,
    required this.onPick,
    this.tune = const Tune(),
    this.none = false,
  });

  final void Function({String cookies, String cookieFile}) onPick;

  /// Lo elegido ahora, para marcarlo.
  final Tune tune;

  /// Si se ofrece "Ninguno".
  final bool none;

  Future<void> _file() async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(
          label: 'cookies.txt',
          extensions: ['txt'],
          uniformTypeIdentifiers: ['public.plain-text']),
    ]);
    if (file != null) onPick(cookieFile: file.path);
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: amber,
        backgroundColor: ivory,
        labelStyle: const TextStyle(color: ink),
        onSelected: (_) => onTap(),
      );

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 6,
        children: [
          if (none) _chip('Ninguno', !tune.hasSession, () => onPick()),
          for (final (value, label) in [
            ('firefox', 'Firefox'),
            ('chrome', 'Chrome'),
            ('edge', 'Edge'),
            ('brave', 'Brave'),
            if (Platform.isMacOS) ('safari', 'Safari'),
          ])
            _chip(label, tune.cookies == value, () => onPick(cookies: value)),
          _chip(
              tune.cookieFile.isEmpty
                  ? 'Archivo…'
                  : tune.cookieFile.split(Platform.pathSeparator).last,
              tune.cookieFile.isNotEmpty,
              _file),
        ],
      );
}

/// Los cajones bajo el boleto: cada uno guarda un grupo de opciones.
class Drawers extends StatefulWidget {
  const Drawers({
    super.key,
    required this.state,
    required this.playlist,
    required this.onPlaylist,
    required this.from,
    required this.to,
  });

  final AppState state;
  final bool playlist;
  final ValueChanged<bool> onPlaylist;
  final TextEditingController from;
  final TextEditingController to;

  @override
  State<Drawers> createState() => _DrawersState();
}

class _DrawersState extends State<Drawers> {
  static const _groups = {
    'Subtítulos': [Extra.subtitles, Extra.autoSubs, Extra.embedSubs],
    'Extras': [
      Extra.cover,
      Extra.chapters,
      Extra.splitChapters,
      Extra.sponsor,
      Extra.thumbnail,
      Extra.liveStart,
    ],
    'Formato': [Extra.mkv, Extra.bitrate320],
    'Archivo': [Extra.description, Extra.infoJson, Extra.simpleNames],
    'Lista': <Extra>[],
    'Recorte': <Extra>[],
    'Red': <Extra>[],
    'Experto': <Extra>[],
  };

  /// Los cajones que se muestran sea cual sea la calidad.
  static const _always = ['Lista', 'Recorte', 'Red', 'Experto'];

  /// Para qué sirve cada opción.
  static const _hints = {
    Extra.subtitles: 'En archivo aparte, español e inglés',
    Extra.autoSubs: 'Los que genera el sitio; pueden fallar',
    Extra.embedSubs: 'Guardados en el mismo archivo',
    Extra.cover: 'La portada dentro del archivo',
    Extra.chapters: 'Para saltar por partes',
    Extra.splitChapters: 'Un archivo por cada parte',
    Extra.sponsor: 'Solo en YouTube',
    Extra.thumbnail: 'La imagen, en un archivo aparte',
    Extra.mkv: 'En lugar de MP4',
    Extra.bitrate320: 'Pesa más; no mejora un audio pobre',
    Extra.description: 'El texto del video, en un archivo aparte',
    Extra.infoJson: 'Título, autor y fecha en un archivo JSON',
    Extra.simpleNames: 'Sin espacios ni acentos',
    Extra.liveStart: 'Solo en directos que lo permiten',
  };

  Widget _switch(
          String label, String hint, bool value, ValueChanged<bool> onChanged) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(label,
            style: const TextStyle(
                color: ink, fontSize: 14, fontWeight: FontWeight.bold)),
        subtitle: Text(hint,
            style: TextStyle(color: ink.withValues(alpha: 0.65))),
        activeThumbColor: Colors.white,
        activeTrackColor: amber,
        inactiveThumbColor: Colors.white,
        inactiveTrackColor: ink.withValues(alpha: 0.2),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        value: value,
        onChanged: onChanged,
      );

  /// El cajón abierto; null si están todos cerrados.
  String? _open;

  /// Lo que sirve con la calidad elegida.
  List<Extra> _useful(String group) => _groups[group]!
      .where((extra) => extra.appliesTo(widget.state.choice))
      .toList();

  static const _marks = {
    'Subtítulos': Mark.subtitles,
    'Extras': Mark.extras,
    'Formato': Mark.format,
    'Archivo': Mark.folder,
    'Lista': Mark.list,
    'Recorte': Mark.cut,
    'Red': Mark.network,
    'Experto': Mark.expert,
  };

  Widget _flap(String group, bool open) {
    final count = _count(group);
    final color = open ? ink : cream;
    return Semantics(
      button: true,
      selected: open,
      child: AspectRatio(
        aspectRatio: 1,
        child: Material(
          color: open ? amber : tile,
          elevation: 3,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => _open = open ? null : group),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // La raya donde se parte la ficha, detrás del dibujo.
                Divider(height: 1, color: night.withValues(alpha: 0.6)),
                Padding(
                  padding: const EdgeInsets.all(4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      children: [
                        Glyph(_marks[group]!,
                            color: open ? ink : gold, size: 26),
                        const SizedBox(height: 6),
                        Text(group,
                            style: TextStyle(
                                color: color,
                                fontSize: 12,
                                fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
                if (count > 0)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: CircleAvatar(
                      radius: 8,
                      backgroundColor: ink,
                      child: Text('$count',
                          style: const TextStyle(
                              color: amber,
                              fontSize: 10,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Cuántas cosas hay marcadas en el cajón.
  int _count(String group) => switch (group) {
        'Lista' => widget.playlist ? 1 : 0,
        'Red' => [_tune.proxy, _tune.rate, _tune.cookies, _tune.cookieFile]
            .where((value) => value.isNotEmpty)
            .length,
        'Experto' => splitArgs(_tune.expert).isEmpty ? 0 : 1,
        'Recorte' =>
          widget.from.text.isEmpty && widget.to.text.isEmpty ? 0 : 1,
        _ => _useful(group).where(widget.state.extras.contains).length,
      };

  Widget _time(TextEditingController controller, String hint) => TextField(
        controller: controller,
        onChanged: (_) => setState(() {}),
        textAlign: TextAlign.center,
        cursorColor: gold,
        style: TextStyle(
            color: gold, fontSize: 18, fontWeight: FontWeight.bold),
        decoration: InputDecoration(
          hintText: '$hint m:ss',
          hintStyle:
              TextStyle(color: cream.withValues(alpha: 0.5), fontSize: 14),
          filled: true,
          fillColor: night,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
        ),
      );

  Tune get _tune => widget.state.tune;

  Widget _write(String label, String hint, String value,
          ValueChanged<String> onChanged,
          {int lines = 1}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: TextFormField(
          initialValue: value,
          onChanged: onChanged,
          minLines: 1,
          maxLines: lines,
          cursorColor: ink,
          style: const TextStyle(color: ink, fontSize: 14),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: const TextStyle(color: ink),
            hintText: hint,
            hintStyle: TextStyle(color: ink.withValues(alpha: 0.45)),
            isDense: true,
          ),
        ),
      );

  Widget _network() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _write('Proxy', 'http://servidor:puerto', _tune.proxy,
                (value) => widget.state.adjust(_tune.copyWith(proxy: value))),
            _write('Velocidad máxima', '2M son 2 MB por segundo', _tune.rate,
                (value) => widget.state.adjust(_tune.copyWith(rate: value))),
            // En el teléfono una app no puede leer la sesión del navegador.
            if (!Platform.isAndroid) ...[
              const SizedBox(height: 6),
              const Text('Usar mi sesión de este navegador o archivo',
                  style: TextStyle(color: ink, fontSize: 12)),
              SessionPicker(
                tune: _tune,
                none: true,
                onPick: ({cookies = '', cookieFile = ''}) => widget.state
                    .adjust(_tune.withSession(
                        cookies: cookies, cookieFile: cookieFile)),
              ),
              Text(
                'Se usa en todas las descargas. El archivo cookies.txt abre '
                'tu cuenta: no lo compartas.',
                style: TextStyle(
                    color: ink.withValues(alpha: 0.65), fontSize: 12),
              ),
            ],
          ],
        ),
      );

  Widget _expert() {
    final blocked = blockedOption(splitArgs(_tune.expert));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _write(
              'Opciones de yt-dlp',
              '--retries 20 --write-comments',
              _tune.expert,
              (value) => widget.state.adjust(_tune.copyWith(expert: value)),
              lines: 4),
          Text(
            blocked == null
                ? 'Se añaden a cada descarga. Úsalas solo si sabes qué hacen.'
                : '"$blocked" no se admite: ejecuta otros programas.',
            style: TextStyle(
                color: blocked == null
                    ? ink.withValues(alpha: 0.65)
                    : const Color(0xFFB3200F),
                fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _content(String group) => switch (group) {
        'Red' => _network(),
        'Experto' => _expert(),
        'Recorte' => Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Expanded(child: _time(widget.from, 'desde')),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Glyph(Mark.to, color: ink),
                ),
                Expanded(child: _time(widget.to, 'hasta')),
              ],
            ),
          ),
        // Una lista de interruptores, separados como un boleto perforado.
        _ => Column(
            children: [
              if (group == 'Lista')
                _switch(
                    'Lista completa',
                    'Elige qué videos de la lista bajar',
                    widget.playlist,
                    widget.onPlaylist),
              for (final (i, extra) in _useful(group).indexed) ...[
                if (i > 0) Divider(height: 1, color: ink.withValues(alpha: 0.2)),
                _switch(extra.label, _hints[extra]!,
                    widget.state.extras.contains(extra),
                    (_) => widget.state.toggle(extra)),
              ],
            ],
          ),
      };

  @override
  Widget build(BuildContext context) {
    final names = _groups.keys
        .where((group) =>
            _always.contains(group) || _useful(group).isNotEmpty)
        .toList();
    final open = names.contains(_open) ? _open : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Filas de cuatro fichas; los huecos mantienen el tamaño.
        for (var start = 0; start < names.length; start += 4)
          Padding(
            padding: EdgeInsets.only(top: start == 0 ? 0 : 8),
            child: Row(
              children: [
                for (var i = start; i < start + 4; i++) ...[
                  if (i > start) const SizedBox(width: 8),
                  Expanded(
                    child: i < names.length
                        ? _flap(names[i], open == names[i])
                        : const SizedBox(),
                  ),
                ],
              ],
            ),
          ),
        if (open != null)
          Container(
            margin: const EdgeInsets.only(top: 8),
            child: Material(
              color: ivory,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: _content(open),
              ),
            ),
          ),
      ],
    );
  }
}
