import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'board.dart';
import 'downloader.dart';
import 'glyphs.dart';
import 'ticket.dart';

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
    ],
    'Formato': [Extra.mkv, Extra.bitrate320],
    'Lista': <Extra>[],
    'Recorte': <Extra>[],
  };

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
    'Lista': Mark.list,
    'Recorte': Mark.cut,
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

  Widget _content(String group) => switch (group) {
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
    // Lista y Recorte no dependen de la calidad.
    final names = _groups.keys.where((group) =>
        group == 'Lista' || group == 'Recorte' || _useful(group).isNotEmpty);
    final open = names.contains(_open) ? _open : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final (i, group) in names.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: _flap(group, open == group)),
            ],
          ],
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
