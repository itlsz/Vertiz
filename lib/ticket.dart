import 'package:material_ui/material_ui.dart';

import 'board.dart';

Color get ivory => Color(light ? 0xFFFFFDF7 : 0xFFF1E8D2);
const _print = Color(0xFF1C1710);
const _stub = 84.0;

/// Una calidad en forma de boleto, con su talón perforado.
class Ticket extends StatelessWidget {
  const Ticket({
    super.key,
    required this.label,
    required this.detail,
    this.weight = '',
    this.share,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String detail;

  /// Peso aproximado; vacío si todavía no se sabe.
  final String weight;

  /// Qué parte del peso mayor es, de 0 a 1, para la barra.
  final double? share;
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
                  height: 54,
                  child: Row(
                    children: [
                      const SizedBox(width: 16),
                      SizedBox(
                        width: 76,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(label,
                              style: const TextStyle(
                                  color: _print,
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              detail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: _print),
                            ),
                            if (share != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 5),
                                child: LinearProgressIndicator(
                                  value: share,
                                  minHeight: 6,
                                  color: _print,
                                  backgroundColor:
                                      _print.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      CustomPaint(
                        painter: const _Dashes(_print, vertical: true),
                        child: SizedBox(
                          width: _stub,
                          height: 54,
                          child: Center(
                            child: Text(
                              weight.isEmpty ? '—' : weight,
                              style: const TextStyle(
                                  color: _print, fontWeight: FontWeight.bold),
                            ),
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
            foregroundColor: ink,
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

const _side = 96.0;

/// El lado que se corta del boleto, con su acción.
class _Stub extends StatelessWidget {
  const _Stub(this.label, {required this.color, this.onTap});

  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        child: InkWell(
          onTap: onTap,
          child: CustomPaint(
            painter: const _Dashes(_print, vertical: true),
            child: Center(
              child: Text(label,
                  style: const TextStyle(
                      color: _print, fontWeight: FontWeight.bold)),
            ),
          ),
        ),
      );
}

/// Un boleto con un aviso y lo que hay que hacer. Sin [onTap], está en marcha.
class NoticeTicket extends StatelessWidget {
  const NoticeTicket({
    super.key,
    required this.title,
    required this.detail,
    required this.action,
    this.onTap,
  });

  final String title;
  final String detail;
  final String action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ClipPath(
        clipper: const _Notches(stub: _side),
        child: Material(
          color: amber,
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, _side + 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            color: _print, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(detail, style: const TextStyle(color: _print)),
                    if (onTap == null) ...[
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                          color: _print, backgroundColor: ivory),
                    ],
                  ],
                ),
              ),
              Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                width: _side,
                child: _Stub(action, color: ivory, onTap: onTap),
              ),
            ],
          ),
        ),
      );
}

/// El boleto en blanco donde se escribe el enlace. Mientras se consulta,
/// una luz roja lo escanea.
class LinkTicket extends StatefulWidget {
  const LinkTicket({
    super.key,
    required this.controller,
    required this.scanning,
    required this.onChanged,
    required this.onPaste,
  });

  final TextEditingController controller;
  final bool scanning;
  final ValueChanged<String> onChanged;
  final VoidCallback onPaste;

  @override
  State<LinkTicket> createState() => _LinkTicketState();
}

class _LinkTicketState extends State<LinkTicket>
    with SingleTickerProviderStateMixin {
  late final _scan = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1300));

  @override
  void didUpdateWidget(LinkTicket old) {
    super.didUpdateWidget(old);
    if (widget.scanning && !MediaQuery.disableAnimationsOf(context)) {
      if (!_scan.isAnimating) _scan.repeat(reverse: true);
    } else {
      _scan.stop();
    }
  }

  @override
  void dispose() {
    _scan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipPath(
        clipper: const _Notches(stub: _side),
        child: Material(
          color: ivory,
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, _side + 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('DESTINO DEL ENLACE',
                        style:
                            TextStyle(color: Color(0xFF6F6248), fontSize: 12)),
                    TextField(
                      controller: widget.controller,
                      minLines: 1,
                      maxLines: 4,
                      onChanged: widget.onChanged,
                      cursorColor: _print,
                      style: const TextStyle(color: _print, fontSize: 16),
                      decoration: const InputDecoration(
                        isDense: true,
                        hintText: 'Pega o escribe un enlace',
                        hintStyle: TextStyle(color: Color(0xFF8A7D60)),
                        enabledBorder: UnderlineInputBorder(
                            borderSide: BorderSide(color: Color(0xFFA99C7D))),
                        focusedBorder: UnderlineInputBorder(
                            borderSide: BorderSide(color: _print, width: 2)),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                width: _side,
                child: _Stub('PEGAR', color: amber, onTap: widget.onPaste),
              ),
              if (widget.scanning)
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _scan,
                      builder: (context, _) => Align(
                        alignment: Alignment(_scan.value * 2 - 1, 0),
                        child: Container(
                          width: 4,
                          decoration: const BoxDecoration(
                            color: laser,
                            boxShadow: [
                              BoxShadow(
                                  color: laser,
                                  blurRadius: 18,
                                  spreadRadius: 4),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}
