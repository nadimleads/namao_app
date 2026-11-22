import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/widgets/app_logo.dart';

/// The logo's mark is written out three times: in the app, in the launcher icon and in
/// the splash logo. These tests keep the three the same and inside the launcher's shape.
void main() {
  /// 41.5 -> "41.5", 35.0 -> "35": the way the numbers are written in Android's files.
  String number(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  String path(List<Offset> points) =>
      'M${points.map((p) => '${number(p.dx)},${number(p.dy)}').join(' L')}';

  for (final file in ['ic_launcher_foreground.xml', 'splash_logo.xml']) {
    test('$file draws the same mark as the app', () {
      final xml = File(
        'android/app/src/main/res/drawable/$file',
      ).readAsStringSync();
      for (final line in [
        AppMarkPainter.rest,
        AppMarkPainter.shaft,
        AppMarkPainter.head,
      ]) {
        expect(xml, contains('android:pathData="${path(line)}"'));
      }
      expect(
        'android:strokeWidth="${number(AppMarkPainter.strokeWidth)}"'
            .allMatches(xml),
        hasLength(3),
      );
      expect(
        xml,
        contains('android:strokeAlpha="${AppMarkPainter.softAlpha}"'),
      );
    });
  }

  test('the mark stays inside the part of the icon every launcher shows', () {
    // Android cuts launcher icons to its own shape; only a circle 66 wide in the middle
    // of the 108 grid is safe on every phone.
    const middle = Offset(54, 54);
    for (final p in [
      ...AppMarkPainter.rest,
      ...AppMarkPainter.shaft,
      ...AppMarkPainter.head,
    ]) {
      final reach = (p - middle).distance + AppMarkPainter.strokeWidth / 2;
      expect(reach, lessThanOrEqualTo(33), reason: '$p reaches $reach');
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets('${brightness.name}: the logo draws at every size the app uses', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.of(brightness),
          home: const Scaffold(
            body: Column(
              children: [
                AppLogo(size: 48),
                AppLogo(size: 56),
                AppLogo(size: 104),
              ],
            ),
          ),
        ),
      );
      expect(find.byType(AppLogo), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    });
  }
}
