import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/features/settings/about_screen.dart';

import 'package:videodownloader/widgets/section_label.dart';

import '../../support/small_phone.dart';

/// The About page must fit a small phone with large text, light and dark.
void main() {
  for (final brightness in Brightness.values) {
    testWidgets('${brightness.name}: fits and scrolls to the end', (
      tester,
    ) async {
      await showOnSmallPhone(tester, const AboutScreen(), brightness);
      expect(find.text('Hi, this is Nadim 👋'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Nadim N Zubary'), 300);
      expect(find.text('Nadim N Zubary'), findsOneWidget);
      expect(find.text('Video and audio downloading app'), findsOneWidget);
      expect(find.text('Version ${AppInfo.version}'), findsOneWidget);
    });
  }

  testWidgets('the sites come right after the hello, before what it can do', (
    tester,
  ) async {
    await showOnSmallPhone(tester, const AboutScreen(), Brightness.light);
    final list = tester.widget<ListView>(find.byType(ListView));
    final labels = [
      for (final w in (list.childrenDelegate as SliverChildListDelegate).children)
        if (w is SectionLabel) w.text,
    ];
    expect(labels.take(2), ['From where you can download', 'What it can do']);
  });
}
