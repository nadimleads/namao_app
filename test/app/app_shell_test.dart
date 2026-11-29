import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/app/app_shell.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/app_updater.dart';
import 'package:videodownloader/engine/download_controller.dart';
import 'package:videodownloader/features/download/download_screen.dart';
import 'package:videodownloader/features/download/widgets/link_card.dart';
import 'package:videodownloader/features/files/files_screen.dart';
import 'package:videodownloader/features/settings/about_screen.dart';
import 'package:videodownloader/features/settings/settings_screen.dart';

import '../support/fake_engine.dart';

/// The tabs: built when first opened, kept afterwards.
void main() {
  testWidgets('a tab is built the first time it is opened, then kept', (
    tester,
  ) async {
    final engine = FakeEngine.install();
    engine.library = [
      {
        'uri': 'content://media/1',
        'name': 'A video.mp4',
        'folder': '',
        'size': 1024,
        'date': 0,
        'mime': 'video/mp4',
      },
    ];
    final controller = DownloadController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AppShell(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    // Only the Download page exists, and the saved files haven't been read.
    expect(find.byType(DownloadScreen), findsOneWidget);
    expect(find.byType(FilesScreen), findsNothing);
    expect(find.byType(SettingsScreen), findsNothing);
    expect(engine.callNames, isNot(contains('library')));

    await tester.tap(find.byIcon(Icons.video_library_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(FilesScreen), findsOneWidget);
    expect(find.text('A video'), findsOneWidget);
    expect(engine.callNames.where((c) => c == 'library'), hasLength(1));
    final filesState = tester.state(find.byType(FilesScreen));

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);

    // Coming back keeps the same page, and reads the files again in case they changed.
    await tester.tap(find.byIcon(Icons.video_library_outlined));
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(FilesScreen)), same(filesState));
    expect(engine.callNames.where((c) => c == 'library'), hasLength(2));
  });

  testWidgets("the phone's Back on another tab goes to Download first, then leaves", (tester) async {
    FakeEngine.install();
    final controller = DownloadController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: AppShell(controller: controller)));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);

    // Back: handled inside the app, the Download tab shows again.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    final download = tester.widget<IndexedStack>(find.byType(IndexedStack).first);
    expect(download.index, 0);

    // Back on the Download tab: not handled, so Android closes the app as usual.
    expect(await tester.binding.handlePopRoute(), isFalse);
  });

  testWidgets('the logo opens the side menu; its rows work; Back closes it first', (tester) async {
    final engine = FakeEngine.install()
      ..release = {'tag': 'v1.0.2', 'apk': 'https://github.com/x/y/releases/download/v1.0.2/a.apk'};
    final controller = DownloadController();
    addTearDown(controller.dispose);
    final updater = AppUpdater(currentVersion: '1.0.2', repo: 'nadimleads/namao_app');
    addTearDown(updater.dispose);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: AppShell(controller: controller, updater: updater),
    ));
    await tester.pumpAndSettle();

    Future<void> openMenu() async {
      await tester.tap(find.byTooltip('Open the menu'));
      await tester.pumpAndSettle();
    }

    await openMenu();
    expect(find.text('About the App'), findsOneWidget);
    expect(find.text('Check for updates'), findsOneWidget);
    expect(find.text('Share Namao'), findsOneWidget);
    expect(find.text("What's new"), findsNothing);

    // The theme can be changed right there.
    addTearDown(() => ThemeChoice.mode.value = ThemeMode.system);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(ThemeChoice.mode.value, ThemeMode.dark);

    // Back closes the menu and stays in the app, on the Download tab.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Check for updates'), findsNothing);
    expect(find.byType(DownloadScreen), findsOneWidget);

    await openMenu();
    await tester.tap(find.text('Check for updates'));
    await tester.pumpAndSettle();
    expect(find.text('You have the newest version (${AppInfo.version}).'), findsOneWidget);

    await openMenu();
    await tester.tap(find.text('Open the download folder'));
    await tester.pumpAndSettle();
    expect(engine.calls.last.method, 'showInFolder');
    expect(engine.calls.last.arguments, {'folder': ''});

    // The audio converter: Android's video picker opens (here the fake engine answers).
    await openMenu();
    await tester.tap(find.text('Audio converter'));
    // Not pumpAndSettle: the progress ring turns until the conversion ends.
    await tester.pump(const Duration(milliseconds: 500));
    expect(engine.calls.map((c) => c.method), contains('convert'));
    engine.done(controller.job!.id, files: ['My holiday.mp3']);
    await tester.pumpAndSettle();

    await openMenu();
    await tester.tap(find.text('About the App'));
    await tester.pumpAndSettle();
    expect(find.byType(AboutScreen), findsOneWidget);
  });

  testWidgets('a shared link brings the Download tab back', (tester) async {
    final engine = FakeEngine.install();
    final controller = DownloadController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AppShell(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    engine.send({'type': 'shared', 'text': 'Look! https://youtu.be/abc'});
    await tester.pumpAndSettle();

    final link = tester.widget<TextField>(find.byType(TextField));
    expect(link.controller!.text, 'https://youtu.be/abc');
    // The Download tab is the one on show again.
    expect(find.byIcon(Icons.download_rounded), findsWidgets);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
  });

  testWidgets('the button in the home header opens About the App', (tester) async {
    FakeEngine.install();
    final controller = DownloadController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AppShell(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('About the App'));
    await tester.pumpAndSettle();
    expect(find.byType(AboutScreen), findsOneWidget);
    expect(find.text('Hi, this is Nadim 👋'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(AboutScreen), findsNothing);
    expect(find.byType(DownloadScreen), findsOneWidget);
  });

  testWidgets('Convert a video to audio: from the home page, under the link card', (tester) async {
    final engine = FakeEngine.install();
    final controller = DownloadController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AppShell(controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    // It sits right below the link card, above the format choices.
    final row = find.text('Convert a video to audio');
    expect(tester.getTopLeft(row).dy, greaterThan(tester.getBottomLeft(find.byType(LinkCard)).dy));
    expect(tester.getTopLeft(row).dy, lessThan(tester.getTopLeft(find.text('Video')).dy));
    await tester.tap(row);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(engine.callNames, contains('convert'));
    expect(controller.job!.fromPhone, isTrue);
    // The progress card shows the video's name, and the row is hidden while it runs.
    expect(find.text('Convert a video to audio'), findsNothing);
    expect(find.text('My holiday.mp4'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    engine.done(controller.job!.id, files: ['My holiday.mp3']);
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('My holiday.mp3'), findsOneWidget);
    // Nothing to "try again" with a link for a conversion.
    expect(find.text('Try again'), findsNothing);
    expect(find.text('Convert a video to audio'), findsOneWidget);

    // And it is no longer in Downloaded Files.
    await tester.tap(find.byTooltip('Downloaded Files'));
    await tester.pumpAndSettle();
    expect(find.text('Convert a video to audio'), findsNothing);
  });
}
