import 'package:material_ui/material_ui.dart';

import 'board.dart';
import 'glyphs.dart';

const ivory = Color(0xFFF1E8D2);
const _print = Color(0xFF1C1710);
const _stub = 64.0;

/// Una calidad en forma de boleto, con su talón perforado.
class Ticket extends StatelessWidget {
  const Ticket({
    super.key,
    required this.label,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        // El elegido sobresale, como un boleto que se está sacando.
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 160),
          padding: EdgeInsets.only(
              bottom: 6, left: selected ? 8 : 0, right: selected ? 0 : 8),
          child: ClipPath(
            clipper: const _Notches(stub: _stub),
            child: Material(
              color: selected ? amber : ivory,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                onTap: onTap,
                child: SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      const SizedBox(width: 16),
                      Text(label,
                          style: const TextStyle(
                              color: _print,
                              fontSize: 22,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: const TextStyle(color: _print),
                        ),
                      ),
                      const SizedBox(width: 10),
                      CustomPaint(
                        painter: const _Dashes(_print, vertical: true),
                        child: const SizedBox(
                          width: _stub,
                          height: 48,
                          child: Center(
                            child: Glyph(Mark.open, color: _print),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// El botón principal, también con forma de boleto.
class TicketButton extends StatelessWidget {
  const TicketButton(
      {super.key, required this.label, required this.color, this.onTap});

  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ClipPath(
        clipper: const _Notches(),
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: night,
            minimumSize: const Size.fromHeight(58),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: onTap,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold)),
          ),
        ),
      );
}

/// Marco de línea punteada, para el selector de video o audio.
class Perforated extends StatelessWidget {
  const Perforated({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _Dashes(
            Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4)),
        child: Padding(padding: const EdgeInsets.all(5), child: child),
      );
}

/// Muerde dos medios círculos: en la perforación o a los lados.
class _Notches extends CustomClipper<Path> {
  const _Notches({this.stub});

  final double? stub;

  @override
  Path getClip(Size size) {
    final centers = stub == null
        ? [Offset(0, size.height / 2), Offset(size.width, size.height / 2)]
        : [
            Offset(size.width - stub!, 0),
            Offset(size.width - stub!, size.height),
          ];
    final holes = Path();
    for (final center in centers) {
      holes.addOval(Rect.fromCircle(center: center, radius: 9));
    }
    return Path.combine(
        PathOperation.difference, Path()..addRect(Offset.zero & size), holes);
  }

  @override
  bool shouldReclip(_Notches old) => old.stub != stub;
}

class _Dashes extends CustomPainter {
  const _Dashes(this.color, {this.vertical = false});

  final Color color;

  /// Solo la línea izquierda; si no, el borde completo.
  final bool vertical;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (vertical) {
      path
        ..moveTo(0, 10)
        ..lineTo(0, size.height - 10);
    } else {
      path.addRRect(RRect.fromRectAndRadius(
          Offset.zero & size, const Radius.circular(10)));
    }
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 10) {
        canvas.drawPath(metric.extractPath(at, at + 5), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) =>
      old.color != color || old.vertical != vertical;
}
