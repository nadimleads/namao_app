import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/engine/app_updater.dart';

import '../support/fake_engine.dart';

/// New versions of the app itself, from the GitHub releases of the public repo.
void main() {
  Map<String, Object?> release(String tag) => {
        'tag': tag,
        'notes': 'Pick videos by name',
        'apk': 'https://github.com/nadimleads/namao_app/releases/download/$tag/namao.apk',
        'size': 54637541,
        'page': 'https://github.com/nadimleads/namao_app/releases/tag/$tag',
      };

  Future<AppUpdater> checked(FakeEngine engine) async {
    final u = AppUpdater(currentVersion: '1.0.0', repo: 'nadimleads/namao_app');
    addTearDown(u.dispose);
    await u.check();
    return u;
  }

  test('which versions count as newer', () {
    const newer = AppUpdater.isNewer;
    expect(newer('1.0.1', '1.0.0'), isTrue);
    expect(newer('v1.1.0', '1.0.0'), isTrue);
    expect(newer('2.0', '1.9.9'), isTrue);
    expect(newer('1.10.0', '1.9.0'), isTrue, reason: 'numbers, not letters');
    expect(newer('1.0.0', '1.0.0'), isFalse);
    expect(newer('v1.0', '1.0.0'), isFalse);
    expect(newer('0.9.0', '1.0.0'), isFalse);
    expect(newer('latest', '1.0.0'), isFalse);
    expect(newer('', '1.0.0'), isFalse);
  });

  test('a newer release on GitHub is offered', () async {
    final engine = FakeEngine.install()..release = release('v1.1.0');
    final u = await checked(engine);
    expect(engine.calls.single.arguments, {'repo': 'nadimleads/namao_app'});
    expect(u.showing, isTrue);
    expect(u.release!.version, '1.1.0');
    expect(u.release!.apkUrl, endsWith('/v1.1.0/namao.apk'));

    u.dismiss();
    expect(u.showing, isFalse);
  });

  test('no release, the same version, or no answer: nothing is offered', () async {
    for (final engine in [
      FakeEngine.install(),
      FakeEngine.install()..release = release('v1.0.0'),
      FakeEngine.install()..release = release('v0.9.0'),
    ]) {
      expect((await checked(engine)).showing, isFalse);
    }
  });

  test('Update now: downloads with progress, then hands over to the installer', () async {
    final engine = FakeEngine.install()
      ..release = release('v1.1.0')
      ..installGate = Completer<void>();
    final u = await checked(engine);

    final installing = u.install();
    await pumpEventQueue();
    expect(u.downloading, isTrue);
    expect(u.percent, -1);
    expect(engine.calls.last.method, 'installUpdate');
    expect(engine.calls.last.arguments, {'url': u.release!.apkUrl});

    engine.updateProgress(42);
    await pumpEventQueue();
    expect(u.percent, 42);

    engine.installGate!.complete();
    await installing;
    expect(u.downloading, isFalse);
    expect(u.error, isNull);
    // Still offered, in case the person backed out of the installer.
    expect(u.showing, isTrue);
  });

  test('a failed update says why, and can be tried again', () async {
    final engine = FakeEngine.install()
      ..release = release('v1.1.0')
      ..updateError = PlatformException(code: 'UPDATE', message: 'Not enough free storage for the update');
    final u = await checked(engine);
    await u.install();
    expect(u.downloading, isFalse);
    expect(u.error, 'Not enough free storage for the update');

    engine.updateError = null;
    await u.install();
    expect(u.error, isNull);
  });

  test('back in the app: asks GitHub again, but not more than every few minutes', () async {
    final engine = FakeEngine.install();
    var now = DateTime(2026, 11, 30, 10);
    final updater = AppUpdater(currentVersion: '1.0.0', repo: 'nadimleads/namao_app', now: () => now);
    addTearDown(updater.dispose);
    int asked() => engine.calls.where((c) => c.method == 'latestRelease').length;

    await updater.check(); // At start: nothing newer yet.
    expect(updater.release, isNull);

    // A release comes out while the app is in the background.
    engine.release = {'tag': 'v1.0.1', 'apk': 'https://github.com/nadimleads/namao_app/releases/download/v1.0.1/a.apk'};
    now = now.add(const Duration(minutes: 1));
    await updater.checkAgain();
    expect(asked(), 1, reason: 'asked a moment ago');

    now = now.add(AppUpdater.recheckAfter);
    await updater.checkAgain();
    expect(asked(), 2);
    expect(updater.release?.version, '1.0.1');

    // Found: no more asking.
    now = now.add(const Duration(hours: 1));
    await updater.checkAgain();
    expect(asked(), 2);
  });
}
