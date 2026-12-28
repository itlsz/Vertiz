import 'package:material_ui/material_ui.dart';

/// Colores del tablero de estación.
const night = Color(0xFF111111);
const tile = Color(0xFF242424);
const amber = Color(0xFFFFB000);
const cream = Color(0xFFF5F5F0);
const sky = Color(0xFF6FD6FF);

/// Letras en fichas que giran hasta formar el texto, como en una estación.
class FlapText extends StatefulWidget {
  const FlapText(this.text,
      {super.key, this.color = cream, this.size = 16, this.cells = 0});

  final String text;
  final Color color;
  final double size;

  /// Fichas mínimas; las que sobran quedan vacías.
  final int cells;

  @override
  State<FlapText> createState() => _FlapTextState();
}

class _FlapTextState extends State<FlapText>
    with SingleTickerProviderStateMixin {
  static const _letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

  late final _turn = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.value = 1;
    } else if (_turn.value == 0) {
      _turn.forward();
    }
  }

  @override
  void didUpdateWidget(FlapText old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text && !MediaQuery.disableAnimationsOf(context)) {
      _turn.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.text.toUpperCase().padRight(widget.cells);
    final size = widget.size;
    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _turn,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < text.length; i++)
              _cell(
                // Se asientan de izquierda a derecha.
                text[i] == ' ' || _turn.value >= (i + 1) / text.length
                    ? text[i]
                    : _letters[((_turn.value * 30).floor() + i * 5) %
                        _letters.length],
                size,
              ),
          ],
        ),
      ),
    );
  }

  Widget _cell(String letter, double size) => Container(
        width: size * 0.82,
        height: size * 1.5,
        margin: const EdgeInsets.only(right: 2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: tile,
          borderRadius: BorderRadius.circular(3),
        ),
        // La raya del medio, donde se parte la ficha.
        foregroundDecoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Colors.transparent,
              night,
              Colors.transparent,
              Colors.transparent,
            ],
            stops: [0, 0.48, 0.5, 0.52, 1],
          ),
        ),
        child: Text(
          letter,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.bold,
            color: widget.color,
            height: 1,
          ),
        ),
      );
}

/// Una línea del tablero: nombre a la izquierda y estado en fichas.
class BoardRow extends StatelessWidget {
  const BoardRow({
    super.key,
    required this.title,
    required this.status,
    this.color = cream,
    this.detail,
    this.actions = const [],
    this.onTap,
    this.cells = 0,
  });

  final String title;
  final String status;
  final Color color;
  final String? detail;
  final List<Widget> actions;
  final VoidCallback? onTap;
  final int cells;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: night,
          borderRadius: BorderRadius.circular(6),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: IconTheme(
                data: const IconThemeData(color: cream, size: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (detail != null)
                            Text(
                              detail!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: cream.withValues(alpha: 0.6),
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FlapText(status, color: color, size: 13, cells: cells),
                    ...actions,
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
