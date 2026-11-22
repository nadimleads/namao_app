import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/engine/download_job.dart';
import 'package:videodownloader/engine/download_options.dart';
import 'package:videodownloader/engine/ytdl.dart';

/// Lines as yt-dlp really prints them. If yt-dlp changes its wording, fix them here first.
void main() {
  DownloadJob newJob() => DownloadJob('1', 'https://youtu.be/abc', const DownloadOptions());

  group('phaseFor', () {
    test('site lines mean it is still getting info', () {
      expect(DownloadJob.phaseFor('[youtube] abc: Downloading webpage'), 'Getting video info…');
      expect(DownloadJob.phaseFor('[youtube:tab] PL1: Downloading playlist'), 'Getting video info…');
    });

    test('post-processing steps', () {
      expect(DownloadJob.phaseFor('[Merger] Merging formats into "a.mp4"'), 'Merging video and audio…');
      expect(DownloadJob.phaseFor('[ExtractAudio] Destination: a.mp3'), 'Converting to MP3…');
      expect(DownloadJob.phaseFor('[EmbedSubtitle] Embedding subtitles in "a.mp4"'), 'Adding subtitles…');
      expect(DownloadJob.phaseFor('[EmbedThumbnail] ffmpeg: Adding thumbnail to "a.mp3"'), 'Adding cover art…');
      expect(DownloadJob.phaseFor('[Metadata] Adding metadata to "a.mp3"'), 'Adding tags…');
      expect(DownloadJob.phaseFor('[SubtitlesConvertor] Converting subtitles'), 'Converting subtitles…');
      expect(DownloadJob.phaseFor('[info] Writing video subtitles to: a.en.vtt'), 'Downloading subtitles…');
    });

    test('a note from the app itself is shown as it is', () {
      expect(DownloadJob.phaseFor('[app] Updating the Engine and trying again…'),
          'Updating the Engine and trying again…');
    });

    test('a new file means downloading', () {
      expect(DownloadJob.phaseFor('[download] Destination: /tmp/1/My Video.f137.mp4'), 'Downloading');
    });

    test('lines that say nothing about the phase', () {
      expect(DownloadJob.phaseFor('[download] 100% of 10.00MiB in 00:05'), isNull);
      expect(DownloadJob.phaseFor('[info] abc: Downloading 1 format(s): 137+140'), isNull);
      expect(DownloadJob.phaseFor('Deleting original file a.f137.mp4'), isNull);
      expect(DownloadJob.phaseFor(''), isNull);
    });
  });

  group('apply', () {
    test('a single video: info, download with size and speed, then merge', () {
      final j = newJob();
      expect(j.phase, 'Starting…');

      j.apply(YtdlProgress('1', line: '[youtube] abc: Downloading webpage'));
      expect(j.phase, 'Getting video info…');
      expect(j.item, isNull);
      expect(j.itemCount, isNull);

      j.apply(YtdlProgress('1',
          title: 'My Video', percent: 0, line: '[download] Destination: /tmp/1/My Video.f137.mp4'));
      expect(j.title, 'My Video');
      expect(j.phase, 'Downloading');
      expect(j.percent, 0);

      j.apply(YtdlProgress('1',
          title: 'My Video',
          percent: 42.5,
          etaSeconds: 12,
          line: '[download]  42.5% of   10.00MiB at    1.50MiB/s ETA 00:12'));
      expect(j.percent, 42.5);
      expect(j.eta, 12);
      expect(j.size, '10.00MiB');
      expect(j.speed, '1.50MiB/s');

      j.apply(YtdlProgress('1', title: 'My Video', percent: 100, line: '[Merger] Merging formats into "a.mp4"'));
      expect(j.phase, 'Merging video and audio…');
      expect(j.speed, isNull);
    });

    test('estimated sizes and the final line', () {
      final j = newJob();
      j.apply(YtdlProgress('1', percent: 3, line: '[download]   3.0% of ~  55.20MiB at  800.00KiB/s ETA 01:07 (frag 2/60)'));
      expect(j.size, '55.20MiB');
      expect(j.speed, '800.00KiB/s');

      j.apply(YtdlProgress('1', percent: 100, line: '[download] 100% of   55.20MiB in 00:00:41 at 1.33MiB/s'));
      expect(j.phase, 'Downloading');
      expect(j.size, '55.20MiB');
      expect(j.speed, '1.33MiB/s');
    });

    test('the next playlist video starts from scratch', () {
      final j = newJob();
      j.apply(YtdlProgress('1', item: 1, itemCount: 3, line: '[download] Downloading item 1 of 3'));
      expect((j.item, j.itemCount), (1, 3));
      expect(j.phase, 'Getting video info…');

      j.apply(YtdlProgress('1',
          item: 1, itemCount: 3, title: 'First', percent: 80, line: '[download]  80.0% of 5.00MiB at 2.00MiB/s ETA 00:01'));
      expect(j.title, 'First');
      expect(j.speed, '2.00MiB/s');

      j.apply(YtdlProgress('1', item: 2, itemCount: 3, line: '[download] Downloading item 2 of 3'));
      expect(j.item, 2);
      expect(j.title, '');
      expect(j.percent, -1);
      expect(j.size, isNull);
      expect(j.speed, isNull);
      expect(j.phase, 'Getting video info…');
    });

    test('reopening the app mid-download catches up from one update', () {
      final j = newJob();
      j.apply(YtdlProgress('1',
          item: 4, itemCount: 9, title: 'Fourth', percent: 61, etaSeconds: 30,
          line: '[download]  61.0% of 20.00MiB at 3.00MiB/s ETA 00:30'));
      expect((j.item, j.itemCount, j.title, j.percent, j.eta), (4, 9, 'Fourth', 61, 30));
      expect(j.phase, 'Downloading');
      expect(j.size, '20.00MiB');
    });

    test('nothing changes once cancelling', () {
      final j = newJob()..cancelling = true;
      j.phase = 'Cancelling…';
      j.apply(YtdlProgress('1', title: 'X', percent: 50, line: '[download]  50.0% of 5.00MiB at 2.00MiB/s ETA 00:01'));
      expect(j.phase, 'Cancelling…');
      expect(j.title, '');
    });
  });

  group('events from Android', () {
    test('progress', () {
      final e = YtdlEvent.parse({
        'type': 'progress', 'id': '7', 'title': 'T', 'item': 2, 'itemCount': 5,
        'progress': 12.5, 'eta': 9, 'line': 'x',
      });
      expect(e, isA<YtdlProgress>());
      e as YtdlProgress;
      expect((e.id, e.title, e.item, e.itemCount, e.percent, e.etaSeconds, e.line), ('7', 'T', 2, 5, 12.5, 9, 'x'));
    });

    test('done', () {
      final e = YtdlEvent.parse({'type': 'done', 'id': '7', 'files': ['a.mp4'], 'error': null, 'canceled': false});
      expect(e, isA<YtdlDone>());
      expect((e as YtdlDone).result.files, ['a.mp4']);
    });

    test('shared link', () {
      final e = YtdlEvent.parse({'type': 'shared', 'text': 'https://youtu.be/abc'});
      expect(e, isA<YtdlShared>());
      expect((e as YtdlShared).text, 'https://youtu.be/abc');
    });
  });
}
