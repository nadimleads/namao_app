import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/download_job.dart';
import 'package:videodownloader/engine/download_options.dart';
import 'package:videodownloader/engine/ytdl.dart';
import 'package:videodownloader/features/download/widgets/app_header.dart';
import 'package:videodownloader/features/download/widgets/download_button.dart';
import 'package:videodownloader/features/download/widgets/link_card.dart';
import 'package:videodownloader/features/download/widgets/options_form.dart';
import 'package:videodownloader/features/download/widgets/outcome_card.dart';
import 'package:videodownloader/features/download/widgets/progress_card.dart';
import 'package:videodownloader/widgets/developer_credit.dart';

/// The screen's pieces must fit a small phone with large text, in light and dark.
/// (A piece that doesn't fit makes the test fail with an overflow error.)
void main() {
  Future<void> show(WidgetTester tester, Widget child, {Brightness brightness = Brightness.light}) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.of(brightness),
      home: MediaQuery(
        data: const MediaQueryData(size: Size(320, 640), textScaler: TextScaler.linear(1.3)),
        child: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: child)),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 500));
  }

  for (final brightness in Brightness.values) {
    group(brightness.name, () {
      testWidgets('options: choosing audio hides quality and subtitles', (tester) async {
        var options = const DownloadOptions();
        await show(
          tester,
          StatefulBuilder(
            builder: (context, setState) =>
                OptionsForm(options: options, onChanged: (o) => setState(() => options = o)),
          ),
          brightness: brightness,
        );
        expect(find.text('1080p'), findsOneWidget);
        expect(find.text('English subtitles'), findsOneWidget);

        await tester.tap(find.text('720p'));
        await tester.pumpAndSettle();
        expect(options.maxHeight, 720);

        await tester.tap(find.text('Audio'));
        await tester.pumpAndSettle();
        expect(options.audioOnly, isTrue);
        expect(find.text('1080p'), findsNothing);
        expect(find.text('English subtitles'), findsNothing);
      });

      testWidgets('playlist choice: this video, all videos, or picked ones', (tester) async {
        var options = const DownloadOptions();
        Widget choice(LinkKind kind) => StatefulBuilder(
              builder: (context, setState) => PlaylistChoice(
                options: options,
                linkKind: kind,
                onChanged: (o) => setState(() => options = o),
              ),
            );
        await show(tester, choice(LinkKind.single), brightness: brightness);
        expect(find.text('All videos'), findsNothing);

        await show(tester, choice(LinkKind.videoInPlaylist), brightness: brightness);
        expect(find.text('This video'), findsOneWidget);
        expect(find.text('Which videos?'), findsNothing);
        await tester.tap(find.text('All videos'));
        await tester.pumpAndSettle();
        expect(options.playlist, isTrue);
        expect(options.playlistItems, isNull);

        // Pick videos: a box appears; what is typed becomes the list.
        await tester.tap(find.text('Pick videos'));
        await tester.pumpAndSettle();
        expect(find.text('Which videos?'), findsOneWidget);
        expect(options.playlistItemsOk, isFalse, reason: 'nothing typed yet');
        await tester.enterText(find.byType(TextField), '5-7, 9');
        await tester.pumpAndSettle();
        expect(options.playlistItems, '5-7, 9');
        expect(options.playlistItemsOk, isTrue);
        expect(options.toArgs(), containsAllInOrder(['--playlist-items', '5:7,9']));

        // Letters can't be typed; a list that doesn't read gets a hint.
        await tester.enterText(find.byType(TextField), '7-5');
        await tester.pumpAndSettle();
        expect(options.playlistItemsOk, isFalse);
        expect(find.textContaining("doesn't read as a list"), findsOneWidget);

        // Back to this video only: the list no longer applies.
        await tester.tap(find.text('This video'));
        await tester.pumpAndSettle();
        expect(options.playlist, isFalse);
        expect(options.playlistItems, isNull);

        // A link to a playlist itself has no "this video".
        options = const DownloadOptions();
        await show(tester, choice(LinkKind.playlistOnly), brightness: brightness);
        expect(find.text('This video'), findsNothing);
        expect(find.text('All videos'), findsOneWidget);
        expect(find.text('Pick videos'), findsOneWidget);
      });

      testWidgets('result card: a refused download in plain words, with Try again', (tester) async {
        var retried = 0;
        await show(
          tester,
          OutcomeCard(
            outcome: JobOutcome(
              files: [],
              error: '[TikTok] 727: Unable to download webpage: HTTP Error 403: Forbidden',
              url: 'https://vt.tiktok.com/ZSpabc/',
              retried: true,
            ),
            onClose: () {},
            onRetry: () => retried++,
          ),
          brightness: brightness,
        );
        expect(find.text('TikTok refused this download'), findsOneWidget);
        expect(find.textContaining('already updated the Engine'), findsOneWidget);
        expect(find.textContaining('Details: [TikTok] 727'), findsOneWidget);
        await tester.ensureVisible(find.text('Try again'));
        await tester.tap(find.text('Try again'));
        expect(retried, 1);

        // Something was saved, or it was cancelled: no Try again.
        await show(
          tester,
          OutcomeCard(
            outcome: JobOutcome(files: ['a.mp4'], error: 'HTTP Error 403: Forbidden'),
            onClose: () {},
            onRetry: () {},
          ),
          brightness: brightness,
        );
        expect(find.text('Try again'), findsNothing);
      });

      testWidgets('header shows the name and the About button', (tester) async {
        await show(tester, const AppHeader(), brightness: brightness);
        expect(find.text('Namao'), findsOneWidget);
        expect(find.byTooltip('About the App'), findsNothing);

        var opened = 0;
        await show(tester, AppHeader(onAbout: () => opened++), brightness: brightness);
        await tester.tap(find.byTooltip('About the App'));
        expect(opened, 1);
      });

      testWidgets('developer credit fits on a small phone', (tester) async {
        await show(tester, const DeveloperCredit(), brightness: brightness);
        expect(find.text('Developed by'), findsOneWidget);
        expect(find.text('Nadim N Zubary'), findsOneWidget);
      });

      testWidgets('link card: paste button, then site and playlist chips', (tester) async {
        final link = TextEditingController();
        addTearDown(link.dispose);
        var pasted = false;
        Widget card() => LinkCard(
            controller: link, enabled: true, linkKind: classifyLink(link.text), onPaste: () => pasted = true);
        await show(tester, card(), brightness: brightness);
        await tester.tap(find.text('Paste'));
        expect(pasted, isTrue);

        link.text = 'https://www.youtube.com/watch?v=abc&list=PL1';
        await show(tester, card(), brightness: brightness);
        expect(find.text('youtube.com'), findsOneWidget);
        expect(find.text('Playlist'), findsOneWidget);
        expect(find.text('Paste'), findsNothing);
      });

      testWidgets('download button: off, getting ready, on', (tester) async {
        await show(tester, const DownloadButton(onPressed: null, waiting: true), brightness: brightness);
        expect(find.text('Getting ready…'), findsOneWidget);

        var taps = 0;
        await show(tester, DownloadButton(onPressed: () => taps++), brightness: brightness);
        await tester.tap(find.text('Download'));
        expect(taps, 1);
      });

      testWidgets('progress card: numbers while downloading, the phase otherwise', (tester) async {
        final job = DownloadJob('1', 'https://youtu.be/abc', const DownloadOptions(maxHeight: 720, subtitles: true))
          ..apply(YtdlProgress('1',
              item: 2,
              itemCount: 12,
              title: 'A very long video title that will not fit on one line of a small phone at all',
              percent: 42.5,
              etaSeconds: 3725,
              line: '[download]  42.5% of ~ 1023.99MiB at  999.99KiB/s ETA 01:02:05'));
        var cancelled = false;
        await show(tester, ProgressCard(job: job, onCancel: () => cancelled = true), brightness: brightness);
        expect(find.text('Video 2 of 12'), findsOneWidget);
        expect(find.text('1023.99MiB'), findsOneWidget);
        expect(find.text('999.99KiB/s'), findsOneWidget);
        expect(find.text('1h 2m'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        expect(cancelled, isTrue);

        job.apply(YtdlProgress('1', item: 2, itemCount: 12, title: 'T', percent: 100, line: '[Merger] Merging'));
        await show(tester, ProgressCard(job: job, onCancel: () {}), brightness: brightness);
        expect(find.text('Merging video and audio…'), findsOneWidget);
        expect(find.text('Size'), findsNothing);
      });

      testWidgets('result card: saved, partly failed, failed, cancelled', (tester) async {
        Future<void> card(JobOutcome o) =>
            show(tester, OutcomeCard(outcome: o, onClose: () {}), brightness: brightness);

        await card(JobOutcome(files: ['Me at the zoo.mp4']));
        expect(find.text('Saved'), findsOneWidget);
        expect(find.text('Me at the zoo.mp4'), findsOneWidget);

        await card(JobOutcome(files: [for (var i = 1; i <= 8; i++) 'List/00$i - Video.mp4'], error: 'Video unavailable'));
        expect(find.text('Saved 8 · some videos failed'), findsOneWidget);
        expect(find.text('…and 3 more'), findsOneWidget);

        await card(JobOutcome(files: [], error: '[youtube] abc: This video is unavailable ' * 4));
        expect(find.text("This video isn't available"), findsOneWidget);

        // A failure nobody has a plain explanation for is shown as the Engine words it.
        await card(JobOutcome(files: [], error: 'Something nobody has seen before ' * 4));
        expect(find.text('Download failed'), findsOneWidget);
        expect(find.textContaining('Update Engine'), findsOneWidget);

        await card(JobOutcome(files: [], canceled: true));
        expect(find.text('Cancelled'), findsOneWidget);
      });
    });
  }
}
