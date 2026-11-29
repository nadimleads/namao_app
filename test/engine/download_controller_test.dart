import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/engine/download_controller.dart';
import 'package:videodownloader/engine/download_options.dart';
import 'package:videodownloader/engine/ytdl.dart';

import '../support/fake_engine.dart';

/// The controller between the Android engine and the screens.
void main() {
  Future<DownloadController> start(FakeEngine engine) async {
    final c = DownloadController();
    addTearDown(c.dispose);
    await pumpEventQueue();
    return c;
  }

  test('starts the engine, then updates it', () async {
    final engine = FakeEngine.install();
    final c = await start(engine);
    expect(c.engine, EngineState.ready);
    expect(c.version, '2026.10.26');
    expect(c.canDownload, isTrue);
    expect(engine.callNames, containsAllInOrder(['init', 'current', 'update']));
  });

  test('says so when the engine cannot start', () async {
    final engine = FakeEngine.install()
      ..initError = PlatformException(code: 'INIT', message: 'no space left');
    final c = await start(engine);
    expect(c.engine, EngineState.failed);
    expect(c.engineMessage, contains('no space left'));
    expect(c.canDownload, isFalse);
  });

  test('progress goes to the job, not to the whole page', () async {
    final engine = FakeEngine.install();
    final c = await start(engine);
    await c.download('https://youtu.be/abc', const DownloadOptions());
    final job = c.job!;

    var pageRedraws = 0;
    var cardRedraws = 0;
    c.addListener(() => pageRedraws++);
    job.addListener(() => cardRedraws++);

    engine.progress(
      job.id,
      title: 'A video',
      percent: 42.5,
      line: '[download]  42.5% of 10.00MiB at 1.00MiB/s ETA 00:10',
    );
    await pumpEventQueue();

    expect(job.title, 'A video');
    expect(job.percent, 42.5);
    expect(job.speed, '1.00MiB/s');
    expect(cardRedraws, 1);
    expect(pageRedraws, 0);
  });

  test('the end of a download reaches the page and the files tab', () async {
    final engine = FakeEngine.install();
    final c = await start(engine);
    await c.download('https://youtu.be/abc', const DownloadOptions());
    final id = c.job!.id;
    var pageRedraws = 0;
    c.addListener(() => pageRedraws++);

    engine.done(id, files: ['A video.mp4']);
    await pumpEventQueue();

    expect(c.job, isNull);
    expect(c.lastOutcome!.ok, isTrue);
    expect(c.lastOutcome!.files, ['A video.mp4']);
    expect(c.libraryChanged.value, 1);
    expect(pageRedraws, 1);
    expect(engine.callNames, contains('clearFinished'));
  });

  test('cancel marks the job and later progress is ignored', () async {
    final engine = FakeEngine.install();
    final c = await start(engine);
    await c.download('https://youtu.be/abc', const DownloadOptions());
    final job = c.job!;
    engine.progress(job.id, percent: 10);
    await pumpEventQueue();

    await c.cancel();
    expect(job.cancelling, isTrue);
    expect(job.phase, 'Cancelling…');
    expect(engine.callNames, contains('cancel'));

    engine.progress(job.id, percent: 55);
    await pumpEventQueue();
    expect(job.percent, 10);
  });

  test('a download that cannot start shows as failed', () async {
    final engine = FakeEngine.install()
      ..startError = PlatformException(code: 'STORAGE', message: 'Not enough storage');
    final c = await start(engine);
    await c.download('https://youtu.be/abc', const DownloadOptions());
    expect(c.job, isNull);
    expect(c.lastOutcome!.ok, isFalse);
    expect(c.lastOutcome!.error, 'Not enough storage');
  });

  test('progress for another download is ignored', () async {
    final engine = FakeEngine.install();
    final c = await start(engine);
    await c.download('https://youtu.be/abc', const DownloadOptions());
    engine.progress('someone-else', percent: 90);
    await pumpEventQueue();
    expect(c.job!.percent, -1);
  });

  test('a refused download that was retried: the page knows the site, the retry and the new Engine', () async {
    final engine = FakeEngine.install();
    final c = await start(engine);
    await c.download('https://vt.tiktok.com/ZSpabc/', const DownloadOptions());
    final id = c.job!.id;

    engine.done(id, error: 'HTTP Error 403: Forbidden', retried: true, version: 'yt-dlp 2026.11.12.233015');
    await pumpEventQueue();

    final outcome = c.lastOutcome!;
    expect(outcome.failed, isTrue);
    expect(outcome.retried, isTrue);
    expect(outcome.url, 'https://vt.tiktok.com/ZSpabc/');
    // The Engine was updated during the download, and Settings shows the new version.
    expect(c.version, '2026.11.12.233015');
    expect(c.engineMessage, 'Engine 2026.11.12.233015');
    expect(c.canDownload, isTrue);
  });

  group('the videos of a playlist', () {
    const url = 'https://www.youtube.com/playlist?list=PL1';
    int asked(FakeEngine engine) => engine.callNames.where((m) => m == 'playlist').length;

    test('are read once per link', () async {
      final engine = FakeEngine.install();
      final c = await start(engine);
      final list = await c.playlist(url);
      expect(list.title, 'Road trip');
      expect([for (final e in list.entries) e.position], [1, 2, 3]);
      expect(list.entries[1].title, 'The long drive');
      expect(list.entries[1].duration, const Duration(seconds: 3725));
      expect(list.entries[2].duration, isNull);

      // Opening the popup again: no second reading.
      await c.playlist(url);
      expect(asked(engine), 1);

      await c.playlist('https://www.youtube.com/playlist?list=PL2');
      expect(asked(engine), 2);
      expect(engine.calls.last.arguments, {'url': 'https://www.youtube.com/playlist?list=PL2'});
    });

    test('a failed reading is tried again next time', () async {
      final engine = FakeEngine.install()
        ..playlistError = PlatformException(code: 'YTDLP', message: 'Unable to download webpage');
      final c = await start(engine);
      await expectLater(c.playlist(url), throwsA(isA<YtdlException>()));
      engine.playlistError = null;
      expect((await c.playlist(url)).entries, hasLength(3));
      expect(asked(engine), 2);
    });

    test('wait for the Engine to start and update first', () async {
      final engine = FakeEngine.install();
      final c = DownloadController();
      addTearDown(c.dispose);
      // Asked right away, while the Engine is still starting.
      final list = await c.playlist(url);
      expect(list.entries, hasLength(3));
      expect(engine.callNames, containsAllInOrder(['init', 'update', 'playlist']));
    });
  });

  group('convert a video from the phone to audio', () {
    test('picking a video starts a job, and the result is marked as from the phone', () async {
      final engine = FakeEngine.install();
      final c = await start(engine);

      expect(await c.convertFromPhone(), isTrue);
      final job = c.job!;
      expect(job.fromPhone, isTrue);
      expect(job.url, 'My holiday.mp4');
      expect(job.options.audioOnly, isTrue);
      expect(c.canDownload, isFalse);

      // Its percentage shows, though nothing is "Downloading".
      engine.progress(job.id, title: 'My holiday', percent: 40, line: '[app] Converting to MP3…');
      await pumpEventQueue();
      expect(job.phase, 'Converting to MP3…');
      expect(job.showsPercent, isTrue);

      var filesChanged = 0;
      c.libraryChanged.addListener(() => filesChanged++);
      engine.done(job.id, files: ['My holiday.mp3']);
      await pumpEventQueue();
      expect(c.job, isNull);
      expect(c.lastOutcome!.ok, isTrue);
      expect(c.lastOutcome!.fromPhone, isTrue);
      expect(filesChanged, 1);
    });

    test('backing out of the picker changes nothing', () async {
      final engine = FakeEngine.install()..pickedVideo = null;
      final c = await start(engine);
      expect(await c.convertFromPhone(), isFalse);
      expect(c.job, isNull);
      expect(c.lastOutcome, isNull);
      expect(c.canDownload, isTrue);
    });

    test('a video that cannot start (phone full) shows as a failed conversion', () async {
      final engine = FakeEngine.install()
        ..startError = PlatformException(code: 'STORAGE', message: 'Not enough free storage: this video needs about 900 MB');
      final c = await start(engine);
      expect(await c.convertFromPhone(), isFalse);
      expect(c.job, isNull);
      expect(c.lastOutcome!.failed, isTrue);
      expect(c.lastOutcome!.fromPhone, isTrue);
    });

    test('it does not start while a download runs', () async {
      final engine = FakeEngine.install();
      final c = await start(engine);
      await c.download('https://youtu.be/abc', const DownloadOptions());
      expect(await c.convertFromPhone(), isFalse);
      expect(engine.callNames, isNot(contains('convert')));
    });
  });
}
