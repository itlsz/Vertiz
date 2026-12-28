import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Los dibujos propios de Vertiz, hechos sobre una cuadrícula de 24.
enum Mark {
  departures,
  queue,
  history,
  settings,
  manual,
  subtitles,
  extras,
  format,
  list,
  cut,
  folder,
  network,
  expert,
  to,
  video,
  audio,
  retry,
  close,
}

class Glyph extends StatelessWidget {
  const Glyph(this.mark, {super.key, this.color, this.size = 24});

  final Mark mark;

  /// Si no se indica, el del botón o texto que lo contiene.
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _Painter(
          mark,
          color ??
              IconTheme.of(context).color ??
              Theme.of(context).colorScheme.onSurface,
        ),
      );
}

class _Painter extends CustomPainter {
  const _Painter(this.mark, this.color);

  final Mark mark;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = color;

    void stroke(List<double> p) {
      final path = Path()..moveTo(p[0], p[1]);
      for (var i = 2; i < p.length; i += 2) {
        path.lineTo(p[i], p[i + 1]);
      }
      canvas.drawPath(path, line);
    }

    void box(double x, double y, double w, double h, [Paint? paint]) =>
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(x, y, w, h), const Radius.circular(2)),
            paint ?? line);

    void dot(double x, double y, double radius) =>
        canvas.drawCircle(Offset(x, y), radius, fill);

    switch (mark) {
      // Dos fichas del tablero, partidas por la mitad.
      case Mark.departures:
        for (final x in [2.0, 13.0]) {
          box(x, 3, 9, 8.2, fill);
          box(x, 12.8, 9, 8.2, fill);
        }
      // Boletos en fila: el primero lleno, los demás esperando.
      case Mark.queue:
        box(3, 3, 18, 6, fill);
        box(3, 11.5, 18, 4);
        stroke([5, 20.5, 19, 20.5]);
      // Un boleto ya usado, con su agujero.
      case Mark.history:
        canvas.drawPath(
            Path()
              ..moveTo(3, 5)
              ..lineTo(21, 5)
              ..lineTo(21, 9)
              ..arcToPoint(const Offset(21, 15),
                  radius: const Radius.circular(3), clockwise: false)
              ..lineTo(21, 19)
              ..lineTo(3, 19)
              ..lineTo(3, 15)
              ..arcToPoint(const Offset(3, 9),
                  radius: const Radius.circular(3), clockwise: false)
              ..close(),
            line);
        dot(12, 12, 2.6);
      // Dos palancas del mostrador.
      case Mark.settings:
        stroke([8, 3, 8, 21]);
        stroke([16, 3, 16, 21]);
        box(4.5, 6, 7, 4.5, fill);
        box(12.5, 13.5, 7, 4.5, fill);
      // Un folleto abierto.
      case Mark.manual:
        stroke([12, 6, 3, 4, 3, 18, 12, 20, 21, 18, 21, 4, 12, 6, 12, 20]);
      // Una pantalla con dos líneas de diálogo.
      case Mark.subtitles:
        box(3, 4, 18, 16);
        stroke([7, 12, 17, 12]);
        stroke([7, 16, 13, 16]);
      // Una estrella de cuatro puntas.
      case Mark.extras:
        stroke([12, 3, 14.5, 9.5, 21, 12, 14.5, 14.5, 12, 21, 9.5, 14.5, 3, 12,
          9.5, 9.5, 12, 3]);
      // Una hoja con la esquina doblada.
      case Mark.format:
        stroke([14, 3, 6, 3, 6, 21, 19, 21, 19, 8, 14, 3, 14, 8, 19, 8]);
      case Mark.list:
        for (final y in [6.0, 12.0, 18.0]) {
          box(3, y - 2, 4, 4, fill);
          stroke([11, y, 21, y]);
        }
      // Una carpeta.
      case Mark.folder:
        stroke([3, 6, 9, 6, 11, 9, 21, 9, 21, 19, 3, 19, 3, 6]);
      // Tres andenes unidos: la red.
      case Mark.network:
        stroke([12, 8, 12, 12, 5, 12, 5, 16]);
        stroke([12, 12, 19, 12, 19, 16]);
        box(9, 2, 6, 6, fill);
        box(2, 16, 6, 6, fill);
        box(16, 16, 6, 6, fill);
      // El cursor de una consola.
      case Mark.expert:
        stroke([4, 6, 10, 12, 4, 18]);
        stroke([13, 18, 20, 18]);
      // Tijera.
      case Mark.cut:
        canvas.drawCircle(const Offset(6, 7), 3, line);
        canvas.drawCircle(const Offset(6, 17), 3, line);
        stroke([8.5, 8.8, 21, 18]);
        stroke([8.5, 15.2, 21, 6]);
      case Mark.to:
        stroke([4, 12, 19, 12]);
        stroke([13, 6, 20, 12, 13, 18]);
      case Mark.video:
        box(3, 4, 18, 16);
        canvas.drawPath(
            Path()
              ..moveTo(9.5, 8)
              ..lineTo(16.5, 12)
              ..lineTo(9.5, 16)
              ..close(),
            fill);
      // Barras de sonido.
      case Mark.audio:
        for (final (x, h) in [
          (4.0, 6.0),
          (8.0, 14.0),
          (12.0, 9.0),
          (16.0, 17.0),
          (20.0, 7.0),
        ]) {
          stroke([x, 12 - h / 2, x, 12 + h / 2]);
        }
      case Mark.retry:
        canvas.drawArc(const Rect.fromLTWH(4, 4, 16, 16), -pi / 4, pi * 1.6,
            false, line);
        stroke([18, 2.5, 18, 7, 13.5, 7]);
      case Mark.close:
        stroke([6, 6, 18, 18]);
        stroke([18, 6, 6, 18]);
    }
  }

  @override
  bool shouldRepaint(_Painter old) => old.mark != mark || old.color != color;
}
