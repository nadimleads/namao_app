import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/app/app_theme.dart';

/// Shows [home] on a small phone (320 wide) with large text. A page that doesn't fit
/// makes the test fail with an overflow error.
Future<void> showOnSmallPhone(
  WidgetTester tester,
  Widget home,
  Brightness brightness,
) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.of(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: const TextScaler.linear(1.3)),
        child: child!,
      ),
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}
