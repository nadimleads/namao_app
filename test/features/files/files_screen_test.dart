import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/download_controller.dart';
import 'package:videodownloader/features/files/files_screen.dart';

import '../../support/fake_engine.dart';

/// Downloaded Files: audio and video are easy to tell apart, and "Show in folder" leads to the file.
void main() {
  Map<String, Object?> file(String name, String mime, {String folder = ''}) => {
        'uri': 'content://media/$name',
        'name': name,
        'folder': folder,
        'size': 4718592,
        'date': DateTime.now().millisecondsSinceEpoch,
        'mime': mime,
      };

  Future<FakeEngine> open(WidgetTester tester, Brightness brightness) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final engine = FakeEngine.install()
      ..library = [
        file('He can\'t take it.mp3', 'audio/mpeg'),
        file('002 - Me at the zoo.mp4', 'video/mp4', folder: 'Untitled List'),
      ];
    final controller = DownloadController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.of(brightness),
      home: MediaQuery(
        data: const MediaQueryData(size: Size(320, 640), textScaler: TextScaler.linear(1.3)),
        child: FilesScreen(controller: controller),
      ),
    ));
    await tester.pumpAndSettle();
    return engine;
  }

  for (final brightness in Brightness.values) {
    testWidgets('${brightness.name}: each file says whether it is audio or video', (tester) async {
      await open(tester, brightness);
      expect(find.text('Audio · MP3'), findsOneWidget);
      expect(find.text('Video · MP4'), findsOneWidget);
    });
  }

  testWidgets('Show in folder opens the file manager at the file\'s folder', (tester) async {
    final engine = await open(tester, Brightness.light);
    await tester.tap(find.byTooltip('More').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show in folder'));
    await tester.pumpAndSettle();
    expect(engine.calls.last.method, 'showInFolder');
    expect(engine.calls.last.arguments, {'folder': 'Untitled List'});
    expect(find.text('Where the file is'), findsNothing);
  });

  testWidgets('a phone that can\'t open the folder gets the path instead', (tester) async {
    final engine = await open(tester, Brightness.light);
    engine.showFolderError = PlatformException(code: 'NO_APP', message: "This phone's file manager can't open the folder");
    await tester.tap(find.byTooltip('More').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show in folder'));
    await tester.pumpAndSettle();
    expect(find.text('Where the file is'), findsOneWidget);
    expect(find.textContaining('Download / Video Downloader'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Where the file is'), findsNothing);
  });
}
