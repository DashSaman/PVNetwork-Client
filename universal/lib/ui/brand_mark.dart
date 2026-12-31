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

/// The repository's JPEG is truncated. Use the existing PVNetwork Android
/// vector artwork from app/src/main/res/drawable/ic_pv_logo.xml.
class PVMarkPainter extends CustomPainter {
  const PVMarkPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 108, size.height / 108);
    final brush = Paint()..color = const Color(0xff090a0d);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 108, 108), brush);
    brush.color = const Color(0xffe8ad34);
    canvas.drawPath(
      Path()
        ..moveTo(54, 12)
        ..lineTo(82, 23)
        ..lineTo(78, 62)
        ..quadraticBezierTo(72, 84, 54, 96)
        ..quadraticBezierTo(36, 84, 30, 62)
        ..lineTo(26, 23)
        ..close(),
      brush,
    );
    brush.color = const Color(0xff111318);
    canvas.drawPath(
      Path()
        ..moveTo(54, 21)
        ..lineTo(73, 29)
        ..lineTo(70, 58)
        ..quadraticBezierTo(66, 74, 54, 83)
        ..quadraticBezierTo(42, 74, 38, 58)
        ..lineTo(35, 29)
        ..close(),
      brush,
    );
    brush.color = const Color(0xfff6c85f);
    canvas.drawCircle(const Offset(54, 46), 9, brush);
    canvas.drawPath(
      Path()
        ..moveTo(49, 48)
        ..lineTo(59, 48)
        ..lineTo(64, 68)
        ..lineTo(44, 68)
        ..close(),
      brush,
    );
    for (final offset in const [Offset(42, 9), Offset(54, 5), Offset(66, 9)]) {
      canvas.drawPath(
        (Path()
              ..moveTo(0, 0)
              ..lineTo(2, 5)
              ..lineTo(7, 6)
              ..lineTo(3, 9)
              ..lineTo(4, 14)
              ..lineTo(0, 11)
              ..lineTo(-4, 14)
              ..lineTo(-3, 9)
              ..lineTo(-7, 6)
              ..lineTo(-2, 5)
              ..close())
            .shift(offset),
        brush,
      );
    }
    brush
      ..color = const Color(0xffe8ad34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(12, 54)
        ..cubicTo(18, 24, 41, 11, 72, 16)
        ..cubicTo(91, 20, 101, 35, 98, 54)
        ..cubicTo(94, 77, 72, 94, 43, 92)
        ..cubicTo(23, 90, 9, 76, 10, 60),
      brush,
    );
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
