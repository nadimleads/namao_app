import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/download_options.dart';
import 'package:videodownloader/features/download/widgets/link_card.dart';
import 'package:videodownloader/features/download/widgets/site_brand.dart';

/// The link card's colour follows the site of the link.
void main() {
  test('each site gets its colours', () {
    final cases = {
      'https://www.youtube.com/watch?v=jNQXAC9IVRw': SiteBrand.youtube,
      'https://youtu.be/jNQXAC9IVRw': SiteBrand.youtube,
      'https://m.youtube.com/shorts/abc': SiteBrand.youtube,
      'https://music.youtube.com/watch?v=abc': SiteBrand.youtube,
      'https://www.facebook.com/reel/123': SiteBrand.facebook,
      'https://fb.watch/abc/': SiteBrand.facebook,
      'https://m.facebook.com/watch/?v=1': SiteBrand.facebook,
      'https://www.instagram.com/reel/abc/': SiteBrand.instagram,
      'https://www.tiktok.com/@a/video/1': SiteBrand.tiktok,
      'https://vm.tiktok.com/abc/': SiteBrand.tiktok,
      'https://vimeo.com/123': SiteBrand.none,
      // Look-alike sites don't count.
      'https://notyoutube.com/x': SiteBrand.none,
      'https://youtube.com.evil.io/x': SiteBrand.none,
      'not a link': SiteBrand.none,
      '': SiteBrand.none,
    };
    cases.forEach((link, brand) {
      expect(SiteBrand.of(link), brand, reason: link);
    });
  });

  test('every brand has three colours, so the change blends smoothly', () {
    for (final b in SiteBrand.values) {
      expect(b.colors, hasLength(3), reason: b.name);
    }
  });

  testWidgets('the card changes colour with the link, and back when cleared', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final link = TextEditingController();
    addTearDown(link.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ListenableBuilder(
              listenable: link,
              builder: (context, _) => LinkCard(
                controller: link,
                enabled: true,
                linkKind: classifyLink(link.text),
                onPaste: () {},
              ),
            ),
          ),
        ),
      ),
    );

    List<Color> cardColors() {
      final card = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byType(LinkCard),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      return ((card.decoration! as BoxDecoration).gradient! as LinearGradient)
          .colors;
    }

    expect(find.text('Put your link here'), findsOneWidget);
    expect(cardColors(), SiteBrand.none.colors);

    final links = {
      'https://youtu.be/jNQXAC9IVRw': SiteBrand.youtube,
      'https://www.facebook.com/reel/123': SiteBrand.facebook,
      'https://www.instagram.com/reel/abc/': SiteBrand.instagram,
      'https://www.tiktok.com/@a/video/1': SiteBrand.tiktok,
      'https://vimeo.com/123': SiteBrand.none,
    };
    for (final MapEntry(key: url, value: brand) in links.entries) {
      link.text = url;
      // Halfway through the blend, then to the end: neither may throw.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(cardColors(), brand.colors, reason: url);
    }

    link.clear();
    await tester.pumpAndSettle();
    expect(cardColors(), SiteBrand.none.colors);
  });
}
