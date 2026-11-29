import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:videodownloader/engine/ytdl.dart';

/// A newer version of the app itself, published as a GitHub release of the public repo, and
/// getting it: the APK is downloaded and Android's installer opens, where the person taps
/// Install. (Separate from the Engine's own updates.) Android never updates an app silently.
class AppUpdater extends ChangeNotifier {
  AppUpdater({required this.currentVersion, required this.repo}) {
    _events = Ytdl.events.listen((e) {
      if (e is YtdlUpdateProgress && downloading) {
        percent = e.percent;
        notifyListeners();
      }
    });
  }

  /// The installed version ("1.0.0").
  final String currentVersion;

  /// "owner/name" on GitHub.
  final String repo;

  late final StreamSubscription<YtdlEvent> _events;

  /// The newer release, once one has been found.
  AppRelease? release;

  /// Its APK is being downloaded.
  bool downloading = false;

  /// 0-100 while downloading; -1 until the size is known.
  int percent = -1;

  /// Why the last try failed, in plain words.
  String? error;

  /// "Later" was tapped: hidden until the app starts again.
  bool dismissed = false;

  /// Whether the home page shows the update.
  bool get showing => release != null && !dismissed;

  /// Asks GitHub once whether a newer version is out. No answer (offline, a private repo, no
  /// release yet) simply means no update is shown; the next app start asks again.
  Future<void> check() async {
    try {
      final r = await Ytdl.latestRelease(repo);
      if (r == null || r.apkUrl.isEmpty || !isNewer(r.version, currentVersion)) return;
      release = r;
      notifyListeners();
    } on Exception {
      // Nothing to show.
    }
  }

  /// "Update now": downloads the new version, then opens Android's installer.
  Future<void> install() async {
    final r = release;
    if (r == null || downloading) return;
    downloading = true;
    percent = -1;
    error = null;
    notifyListeners();
    try {
      await Ytdl.installUpdate(r.apkUrl);
    } on YtdlException catch (e) {
      error = e.message;
    }
    // The installer is open now (or it failed). If the person backs out of it, the card
    // stays, so they can tap Update now again.
    downloading = false;
    notifyListeners();
  }

  void dismiss() {
    dismissed = true;
    notifyListeners();
  }

  /// True when [version] ("1.1.0", "v1.1.0") is higher than [than]. Anything that doesn't
  /// start with a number is never newer.
  static bool isNewer(String version, String than) {
    List<int>? parts(String v) =>
        RegExp(r'^[vV]?(\d+(?:\.\d+)*)').firstMatch(v.trim())?.group(1)!.split('.').map(int.parse).toList();
    final a = parts(version);
    final b = parts(than);
    if (a == null || b == null) return false;
    for (var i = 0; i < max(a.length, b.length); i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  @override
  void dispose() {
    _events.cancel();
    super.dispose();
  }
}
