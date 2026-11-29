import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/app_updater.dart';
import 'package:videodownloader/engine/download_job.dart';
import 'package:videodownloader/engine/download_options.dart';
import 'package:videodownloader/engine/ytdl.dart';
import 'package:videodownloader/features/download/widgets/app_header.dart';
import 'package:videodownloader/features/download/widgets/download_button.dart';
import 'package:videodownloader/features/download/widgets/link_card.dart';
import 'package:videodownloader/features/download/widgets/options_form.dart';
import 'package:videodownloader/features/download/widgets/outcome_card.dart';
import 'package:videodownloader/features/download/widgets/playlist_picker.dart';
import 'package:videodownloader/features/download/widgets/progress_card.dart';
import 'package:videodownloader/widgets/app_logo.dart';
import 'package:videodownloader/widgets/developer_credit.dart';

import '../../support/fake_engine.dart';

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
        var picks = 0;
        Widget choice(LinkKind kind) => StatefulBuilder(
              builder: (context, setState) => PlaylistChoice(
                options: options,
                linkKind: kind,
                onChanged: (o) => setState(() => options = o),
                onPick: () => picks++,
              ),
            );
        await show(tester, choice(LinkKind.single), brightness: brightness);
        expect(find.text('All videos'), findsNothing);

        await show(tester, choice(LinkKind.videoInPlaylist), brightness: brightness);
        expect(find.text('This video'), findsOneWidget);
        await tester.tap(find.text('All videos'));
        await tester.pumpAndSettle();
        expect(options.playlist, isTrue);
        expect(options.playlistItems, isNull);

        // Pick videos opens the popup; nothing changes until videos are ticked there.
        await tester.tap(find.text('Pick videos'));
        await tester.pumpAndSettle();
        expect(picks, 1);
        expect(options.playlistItems, isNull);

        // Ticked in the popup: a row says how many, and opens the popup again.
        options = options.withPlaylistItems('1-3,7');
        await show(tester, choice(LinkKind.videoInPlaylist), brightness: brightness);
        expect(find.text('4 videos picked'), findsOneWidget);
        await tester.tap(find.text('4 videos picked'));
        expect(picks, 2);

        // Back to this video only: the picked ones no longer apply.
        await tester.tap(find.text('This video'));
        await tester.pumpAndSettle();
        expect(options.playlist, isFalse);
        expect(options.playlistItems, isNull);
        expect(find.textContaining('picked'), findsNothing);

        // A link to a playlist itself has no "this video".
        options = const DownloadOptions();
        await show(tester, choice(LinkKind.playlistOnly), brightness: brightness);
        expect(find.text('This video'), findsNothing);
        expect(find.text('All videos'), findsOneWidget);
        expect(find.text('Pick videos'), findsOneWidget);
      });

      group('pick videos popup', () {
        String title(int i) => 'Clip $i: a rather long title that needs two lines on a small phone';
        final info = PlaylistInfo('Road trip with a name too long for one line of the popup', [
          for (var i = 1; i <= 12; i++)
            PlaylistEntry(i, title(i), duration: Duration(seconds: i == 2 ? 3725 : 60 * i + 5)),
        ]);

        /// A button that opens the popup; what it returns lands in [result].
        Future<void> open(WidgetTester tester, Future<PlaylistInfo> Function() load,
            {Set<int> picked = const {}, void Function(PlaylistPick?)? result}) async {
          await show(
            tester,
            Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  final pick = await showPlaylistPicker(context, load: load, picked: picked);
                  result?.call(pick);
                },
                child: const Text('open'),
              ),
            ),
            brightness: brightness,
          );
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
        }

        testWidgets('names with checkboxes, and Select all at the top', (tester) async {
          PlaylistPick? picked;
          var closed = false;
          await open(tester, () async => info, picked: {2}, result: (r) {
            picked = r;
            closed = true;
          });
          expect(find.text('Pick videos'), findsOneWidget);
          expect(find.text(info.title), findsOneWidget);
          expect(find.text(title(1)), findsOneWidget);
          expect(find.text('Video 1 · 1:05'), findsOneWidget);
          expect(find.text('Video 2 · 1:02:05'), findsOneWidget);
          // What was picked before is ticked again.
          expect(find.text('1 of 12'), findsOneWidget);
          expect(find.text('Done · 1 video'), findsOneWidget);

          await tester.tap(find.text('Select all'));
          await tester.pumpAndSettle();
          expect(find.text('12 of 12'), findsOneWidget);
          expect(find.text('Done · 12 videos'), findsOneWidget);

          // Everything ticked: Select all unticks everything, and Done waits for a tick.
          await tester.tap(find.text('Select all'));
          await tester.pumpAndSettle();
          expect(find.text('0 of 12'), findsOneWidget);
          await tester.tap(find.text('Tick the videos you want'));
          await tester.pumpAndSettle();
          expect(closed, isFalse);

          await tester.tap(find.text(title(1)));
          await tester.tap(find.text(title(3)));
          await tester.pumpAndSettle();
          expect(find.text('2 of 12'), findsOneWidget);
          await tester.tap(find.text('Done · 2 videos'));
          await tester.pumpAndSettle();
          expect(closed, isTrue);
          expect(picked!.positions, {1, 3});
          expect(picked!.total, 12);
          expect(find.text('Pick videos'), findsNothing);
        });

        testWidgets('closing it keeps what was chosen before', (tester) async {
          var closed = false;
          PlaylistPick? picked;
          await open(tester, () async => info, result: (r) {
            picked = r;
            closed = true;
          });
          await tester.tap(find.text(title(4)));
          await tester.tap(find.byTooltip('Close'));
          await tester.pumpAndSettle();
          expect(closed, isTrue);
          expect(picked, isNull);
        });

        testWidgets('a playlist that cannot be read: Try again', (tester) async {
          var loads = 0;
          await open(tester, () async {
            loads++;
            if (loads == 1) throw YtdlException('YTDLP', 'The playlist does not exist');
            return info;
          });
          expect(find.text("Couldn't load the videos"), findsOneWidget);
          expect(find.text('Details: The playlist does not exist'), findsOneWidget);

          await tester.tap(find.text('Try again'));
          await tester.pumpAndSettle();
          expect(loads, 2);
          expect(find.text(title(1)), findsOneWidget);
          expect(find.text('Select all'), findsOneWidget);
        });
      });

      testWidgets('header: a glowing Update button with the version, only when a newer one is out', (tester) async {
        final engine = FakeEngine.install();
        final updater = AppUpdater(currentVersion: '1.0.0', repo: 'nadimleads/namao_app');
        addTearDown(updater.dispose);
        Widget header({bool busy = false}) =>
            AppHeader(onMenu: () {}, onAbout: () {}, updater: updater, busy: busy);

        // Nothing out yet: only the name and the About button.
        await show(tester, header(), brightness: brightness);
        expect(find.text('Update'), findsNothing);
        expect(find.byTooltip('About the App'), findsOneWidget);

        engine
          ..release = {
            'tag': 'v1.1.0',
            'apk': 'https://github.com/nadimleads/namao_app/releases/download/v1.1.0/namao.apk',
            'page': 'https://github.com/nadimleads/namao_app/releases/tag/v1.1.0',
          }
          ..installGate = Completer<void>();
        await updater.check();
        await tester.pumpAndSettle();
        expect(find.text('Update'), findsOneWidget);
        expect(find.text('v1.1.0'), findsOneWidget);
        expect(find.bySemanticsLabel('Update to version 1.1.0'), findsOneWidget);
        // Beside the About button, on its left.
        expect(tester.getCenter(find.text('Update')).dx,
            lessThan(tester.getCenter(find.byTooltip('About the App')).dx));

        // While a download runs, installing would end it: it asks to wait.
        await show(tester, header(busy: true), brightness: brightness);
        await tester.tap(find.text('Update'));
        await tester.pump();
        expect(find.text('Finish or cancel the download first, then update.'), findsOneWidget);
        expect(engine.calls.where((c) => c.method == 'installUpdate'), isEmpty);

        // Tapped: it shows how far the download is.
        await show(tester, header(), brightness: brightness);
        await tester.tap(find.text('Update'));
        await tester.pump();
        expect(find.text('Updating'), findsOneWidget);
        engine.updateProgress(42);
        await tester.pump();
        expect(find.text('42%'), findsOneWidget);

        // Android's installer is open (or was closed): the button is back.
        engine.installGate!.complete();
        await tester.pumpAndSettle();
        expect(find.text('Update'), findsOneWidget);
        expect(find.text('v1.1.0'), findsOneWidget);
      });

      testWidgets('header: a failed update in plain words, Try again and the release page', (tester) async {
        final engine = FakeEngine.install()
          ..release = {
            'tag': 'v1.1.0',
            'apk': 'https://github.com/nadimleads/namao_app/releases/download/v1.1.0/namao.apk',
            'page': 'https://github.com/nadimleads/namao_app/releases/tag/v1.1.0',
          }
          ..updateError = PlatformException(
            code: 'UPDATE',
            message: 'This update was signed differently from the Namao on this phone, so Android can\'t '
                'install it over it. Uninstall Namao, then install the new version from the release page.',
          );
        final updater = AppUpdater(currentVersion: '1.0.0', repo: 'nadimleads/namao_app');
        addTearDown(updater.dispose);
        await updater.check();
        await show(tester, AppHeader(onAbout: () {}, updater: updater), brightness: brightness);
        await tester.tap(find.text('Update'));
        await tester.pumpAndSettle();
        expect(find.text("Couldn't update"), findsOneWidget);
        expect(find.textContaining('signed differently'), findsOneWidget);

        // Try again asks again, and fails again the same way.
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(engine.calls.where((c) => c.method == 'installUpdate'), hasLength(2));
        expect(find.text("Couldn't update"), findsOneWidget);

        await tester.tap(find.text('Release page'));
        await tester.pumpAndSettle();
        expect(find.text("Couldn't update"), findsNothing);
        expect(engine.calls.last.method, 'openUrl');
        expect(engine.calls.last.arguments, {'url': 'https://github.com/nadimleads/namao_app/releases/tag/v1.1.0'});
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
        var menu = 0;
        await show(tester, AppHeader(onMenu: () => menu++, onAbout: () => opened++), brightness: brightness);
        await tester.tap(find.byTooltip('About the App'));
        expect(opened, 1);
        // No ☰ button: the logo (and the name next to it) open the menu.
        expect(find.byIcon(Icons.menu_rounded), findsNothing);
        await tester.tap(find.byType(AppLogo));
        await tester.tap(find.text('Namao'));
        expect(menu, 2);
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
        expect(find.text('…and 6 more'), findsOneWidget);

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
