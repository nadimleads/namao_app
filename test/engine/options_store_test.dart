import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/engine/download_options.dart';
import 'package:videodownloader/engine/options_store.dart';

import '../support/fake_engine.dart';

/// The choices used last time are remembered for the next start.
void main() {
  test('nothing saved yet', () async {
    FakeEngine.install();
    expect(await OptionsStore.load(), isNull);
  });

  test('saved choices come back, except the playlist choice', () async {
    FakeEngine.install();
    OptionsStore.save(
      const DownloadOptions(
        audioOnly: true,
        maxHeight: 720,
        subtitles: true,
        playlist: true,
      ),
    );
    await pumpEventQueue();

    final loaded = await OptionsStore.load();
    expect(loaded!.audioOnly, isTrue);
    expect(loaded.maxHeight, 720);
    expect(loaded.subtitles, isTrue);
    expect(loaded.playlist, isFalse);
  });

  test('unreadable saved choices fall back to none', () async {
    final engine = FakeEngine.install();
    engine.settings['options'] = 'not json';
    expect(await OptionsStore.load(), isNull);
  });
}
