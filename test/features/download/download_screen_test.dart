import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/app_updater.dart';
import 'package:videodownloader/engine/download_controller.dart';
import 'package:videodownloader/features/download/download_screen.dart';

import '../../support/fake_engine.dart';

/// The main page as a whole, with the Android side faked.
void main() {
  Future<DownloadController> open(WidgetTester tester, {AppUpdater? updater}) async {
    final controller = DownloadController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: DownloadScreen(controller: controller, updater: updater),
    ));
    await tester.pumpAndSettle();
    return controller;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('a playlist link: tick some videos by name, then download only those', (tester) async {
    final engine = FakeEngine.install();
    await open(tester);
    await tester.enterText(find.byType(TextField), 'https://www.youtube.com/playlist?list=PL1');
    await tester.pumpAndSettle();

    await tap(tester, find.text('Pick videos'));
    expect(find.text('Road trip'), findsOneWidget);
    expect(find.text('Leaving home'), findsOneWidget);
    expect(engine.calls.lastWhere((c) => c.method == 'playlist').arguments,
        {'url': 'https://www.youtube.com/playlist?list=PL1'});

    await tester.tap(find.text('Leaving home'));
    await tester.tap(find.text('Arriving'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done · 2 videos'));
    await tester.pumpAndSettle();
    expect(find.text('2 videos picked'), findsOneWidget);

    await tester.ensureVisible(find.text('Download'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Download'));
    // Not pumpAndSettle: the progress card's ring turns until the download ends.
    await tester.pump(const Duration(milliseconds: 500));
    final start = engine.calls.lastWhere((c) => c.method == 'start');
    final args = (start.arguments as Map)['options'] as List;
    expect(args, containsAllInOrder(['--yes-playlist', '--ignore-errors', '--playlist-items', '1,3']));
  });

  testWidgets('ticking all of them is the same as All videos', (tester) async {
    FakeEngine.install();
    await open(tester);
    await tester.enterText(find.byType(TextField), 'https://www.youtube.com/playlist?list=PL1');
    await tester.pumpAndSettle();

    await tap(tester, find.text('Pick videos'));
    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done · 3 videos'));
    await tester.pumpAndSettle();
    expect(find.textContaining('picked'), findsNothing);
  });

  testWidgets('a new link forgets the videos ticked in the old one', (tester) async {
    FakeEngine.install();
    await open(tester);
    await tester.enterText(find.byType(TextField), 'https://www.youtube.com/watch?v=abc&list=PL1');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Pick videos'));
    await tester.tap(find.text('The long drive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done · 1 video'));
    await tester.pumpAndSettle();
    expect(find.text('1 video picked'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'https://www.youtube.com/watch?v=xyz&list=PL2');
    await tester.pumpAndSettle();
    expect(find.textContaining('picked'), findsNothing);
  });

  testWidgets('a newer version of the app: the Update button sits in the header, beside About', (tester) async {
    FakeEngine.install().release = {
        'tag': 'v9.0.0',
        'apk': 'https://github.com/nadimleads/namao_app/releases/download/v9.0.0/namao.apk',
    };
    final updater = AppUpdater(currentVersion: '1.0.0', repo: 'nadimleads/namao_app');
    addTearDown(updater.dispose);
    await updater.check();
    await open(tester, updater: updater);

    expect(find.text('Update'), findsOneWidget);
    expect(find.text('v9.0.0'), findsOneWidget);
    // In the header row: level with the name, above the link box. The old card is gone.
    final button = tester.getCenter(find.text('Update')).dy;
    expect((button - tester.getCenter(find.text('Namao')).dy).abs(), lessThan(24));
    expect(button, lessThan(tester.getTopLeft(find.byType(TextField)).dy));
    expect(find.text('Update available'), findsNothing);
  });

  testWidgets('up to date: no Update button at all', (tester) async {
    FakeEngine.install().release = {'tag': 'v1.0.0', 'apk': 'https://github.com/x/y/releases/download/v1.0.0/a.apk'};
    final updater = AppUpdater(currentVersion: '1.0.0', repo: 'nadimleads/namao_app');
    addTearDown(updater.dispose);
    await updater.check();
    await open(tester, updater: updater);
    expect(find.text('Update'), findsNothing);
    expect(find.text('v1.0.0'), findsNothing);
  });
}
