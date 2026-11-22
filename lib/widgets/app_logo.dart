import 'package:flutter/material.dart';
import 'package:videodownloader/app/app_theme.dart';

/// The app's logo: the mark on the accent gradient, as a rounded square.
/// It matches the launcher icon.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppTheme.accent,
        borderRadius: BorderRadius.circular(size / 3),
        boxShadow: [
          BoxShadow(
            color: AppTheme.accent.colors.first.withValues(alpha: 0.35),
            blurRadius: size / 3,
            offset: Offset(0, size / 8),
          ),
        ],
      ),
      child: const CustomPaint(painter: AppMarkPainter()),
    );
  }
}

/// The mark itself: the letter N whose left leg is a download arrow. The arrow is solid
/// and the rest of the N is softer, so the arrow stands out.
///
/// The numbers are on the 108-wide grid Android uses for launcher icons, and the same
/// shapes are written out in android/app/src/main/res/drawable/ic_launcher_foreground.xml
/// and splash_logo.xml. Change all three together, then run tool/launcher_icons.dart for
/// the PNG icons that Android 7 uses.
class AppMarkPainter extends CustomPainter {
  const AppMarkPainter({this.color = Colors.white, this.window = 84});

  final Color color;

  /// How much of the 108-wide grid fits across the box. The mark is about 52 wide, so a
  /// smaller window makes it look bigger. A launcher shows 72.
  final double window;

  static const strokeWidth = 9.0;
  static const softAlpha = 0.6;

  /// The arrow: its shaft and its head.
  static const shaft = [Offset(41.5, 35), Offset(41.5, 74)];
  static const head = [Offset(32.5, 65), Offset(41.5, 74), Offset(50.5, 65)];

  /// The rest of the N: the diagonal and the right leg.
  static const rest = [Offset(41.5, 35), Offset(75, 69.5), Offset(75, 35)];

  /// The middle of the mark, which goes to the middle of the box.
  static const center = Offset(53.75, 54.5);

  static Path _line(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide / window;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(unit)
      ..translate(-center.dx, -center.dy);
    final solid = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final soft = Paint()
      ..color = color.withValues(alpha: color.a * softAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(_line(rest), soft)
      ..drawPath(_line(shaft), solid)
      ..drawPath(_line(head), solid);
  }

  @override
  bool shouldRepaint(AppMarkPainter old) =>
      old.color != color || old.window != window;
}
