import 'package:flutter/material.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40});
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(size * .31),
      child: CustomPaint(
        size: Size.square(size),
        painter: const PVMarkPainter(),
      ),
    ),
  );
}

/// The same opaque, scalable mark is rendered by the native packaging tool.
class PVMarkPainter extends CustomPainter {
  const PVMarkPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 108, size.height / 108);
    final pen = Paint()..color = const Color(0xff1649d5);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 108, 108), pen);
    pen.color = const Color(0xffffffff);
    canvas.drawPath(
      Path()
        ..moveTo(54, 13)
        ..lineTo(88, 26)
        ..lineTo(88, 45)
        ..quadraticBezierTo(88, 77, 54, 96)
        ..quadraticBezierTo(20, 77, 20, 45)
        ..lineTo(20, 26)
        ..close(),
      pen,
    );
    pen.color = const Color(0xff1649d5);
    canvas.drawPath(
      Path()
        ..moveTo(31, 40)
        ..lineTo(46, 45)
        ..lineTo(54, 62)
        ..lineTo(70, 32)
        ..lineTo(80, 28)
        ..lineTo(54, 81)
        ..close(),
      pen,
    );
    pen.color = const Color(0xff64dcd2);
    canvas.drawCircle(const Offset(54, 34), 6, pen);
  }

  @override
  bool shouldRepaint(PVMarkPainter oldDelegate) => false;
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key});
  @override
  Widget build(BuildContext context) => const Directionality(
    textDirection: TextDirection.ltr,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandMark(size: 36),
        SizedBox(width: 10),
        Flexible(
          child: Text(
            'PVNetwork',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 21,
              letterSpacing: -.7,
            ),
          ),
        ),
      ],
    ),
  );
}
