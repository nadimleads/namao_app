import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/features/settings/support_card.dart';
import 'package:videodownloader/features/settings/widgets/glow_card.dart';

void main() {
  Future<void> show(WidgetTester tester, Widget child, Brightness b) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.of(b),
      home: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: child)),
    ));
  }

  for (final b in Brightness.values) {
    testWidgets('${b.name}: glow card opens on tap', (tester) async {
      var taps = 0;
      await show(
        tester,
        GlowCard(
          colors: const [Color(0xFFFACC15), Color(0xFFFEF3C7)],
          foreground: const Color(0xFF422006),
          icon: Icons.folder_rounded,
          title: 'Download / Video Downloader',
          subtitle: 'Tap to see your Downloaded Files',
          onTap: () => taps++,
        ),
        b,
      );
      await tester.tap(find.text('Download / Video Downloader'));
      expect(taps, 1);
    });

    testWidgets('${b.name}: support form starts on Idea', (tester) async {
      await show(tester, const SupportCard(), b);
      expect(find.text('What would you like Namao to do?'), findsOneWidget);
      await tester.tap(find.text('Bug'));
      await tester.pumpAndSettle();
      expect(find.textContaining('What went wrong?'), findsOneWidget);
    });
  }
}
