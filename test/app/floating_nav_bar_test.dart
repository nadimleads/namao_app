import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/app/floating_nav_bar.dart';

import '../support/small_phone.dart';

/// The floating bar must fit a small phone with large text, and switch tabs by tap and
/// by screen reader, light and dark.
void main() {
  const items = [
    NavItem(
      icon: Icons.download_outlined,
      selectedIcon: Icons.download_rounded,
      label: 'Download',
      dot: true,
    ),
    NavItem(
      icon: Icons.video_library_outlined,
      selectedIcon: Icons.video_library_rounded,
      label: 'Files',
    ),
    NavItem(
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
      label: 'Settings',
    ),
  ];

  for (final brightness in Brightness.values) {
    testWidgets('${brightness.name}: switches tabs, by tap and screen reader', (
      tester,
    ) async {
      var tab = 0;
      await showOnSmallPhone(
        tester,
        StatefulBuilder(
          builder: (context, setState) => Scaffold(
            extendBody: true,
            body: Center(child: Text('tab $tab')),
            bottomNavigationBar: FloatingNavBar(
              items: items,
              selected: tab,
              onSelected: (i) => setState(() => tab = i),
            ),
          ),
        ),
        brightness,
      );
      // Icons only; the chosen tab shows its filled icon in the round indicator.
      expect(find.text('Download'), findsNothing);
      expect(find.byIcon(Icons.settings_outlined), findsOneWidget);

      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(find.text('tab 2'), findsOneWidget);
      expect(find.byIcon(Icons.settings_outlined), findsNothing);

      final handle = tester.ensureSemantics();
      await tester.tap(find.bySemanticsLabel('Files'));
      await tester.pumpAndSettle();
      expect(find.text('tab 1'), findsOneWidget);
      handle.dispose();
    });
  }
}
