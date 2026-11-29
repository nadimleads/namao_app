import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:videodownloader/engine/download_job.dart';
import 'package:videodownloader/engine/download_options.dart';
import 'package:videodownloader/engine/ytdl.dart';

enum EngineState { starting, updating, ready, failed }

/// Keeps the engine state and the current download; the screens listen to it.
///
/// It tells its listeners when the engine's state changes and when a download starts or
/// ends. The steady stream of progress while one runs goes through the [DownloadJob]
/// instead, so it doesn't redraw whole pages.
class DownloadController extends ChangeNotifier {
  DownloadController() {
    _eventSub = Ytdl.events.listen(_onEvent);
    _start();
  }

  late final StreamSubscription<YtdlEvent> _eventSub;

  EngineState engine = EngineState.starting;
  String? version;
  String engineMessage = 'Preparing engine…';

  DownloadJob? job;
  JobOutcome? lastOutcome;

  /// Text another app shared into this one; the screen takes it and sets this back to null.
  final sharedText = ValueNotifier<String?>(null);

  /// Goes up each time a download ends, so the Files tab knows to reload.
  final libraryChanged = ValueNotifier<int>(0);

  bool get canDownload => engine == EngineState.ready && job == null;
  bool get canUpdate =>
      (engine == EngineState.ready || engine == EngineState.failed) && job == null && version != null;

  /// Done once the Engine has started and had its first update (or failed, or a running
  /// download was picked up instead).
  final _startup = Completer<void>();

  Future<void> _start() async {
    // The app may have been opened by "Share" from another app.
    try {
      final shared = await Ytdl.takeShared();
      if (shared != null) sharedText.value = shared;
    } on Exception {
      // Not worth stopping for.
    }
    try {
      try {
        version = await Ytdl.init();
        engine = EngineState.ready;
        engineMessage = 'Engine $version';
        notifyListeners();
      } on YtdlException catch (e) {
        engine = EngineState.failed;
        engineMessage = 'Engine failed to start: $e';
        notifyListeners();
        return;
      }
      // The app may have been closed while a download kept going in the background.
      await _reconnect();
      if (job != null) return; // Don't update yt-dlp under a running download.
      // The yt-dlp inside the library is old; YouTube usually needs the newest one.
      await update();
    } finally {
      _startup.complete();
    }
  }

  /// Updates yt-dlp. Returns a short message for the screen.
  Future<String> update() async {
    if (job != null) return 'Wait for the download to finish';
    engine = EngineState.updating;
    engineMessage = 'Checking for an Engine update…';
    notifyListeners();
    String message;
    try {
      final (upToDate, v) = await Ytdl.update();
      version = v;
      message = upToDate ? 'The Engine is up to date ($v)' : 'Engine updated to $v';
      engineMessage = 'Engine $v';
    } on YtdlException catch (e) {
      // Not fatal: the current yt-dlp still works for many sites.
      message = 'Update failed: $e';
      engineMessage = 'Engine $version (update failed)';
    }
    engine = EngineState.ready;
    notifyListeners();
    return message;
  }

  /// Lets the user pick a video on the phone and makes an MP3 from it. Returns true when
  /// a conversion started (false: something is already running, or no video was picked).
  Future<bool> convertFromPhone() async {
    if (!canDownload) return false;
    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final String? name;
    try {
      name = await Ytdl.convert(id);
    } on YtdlException catch (e) {
      lastOutcome = JobOutcome(files: const [], error: e.message, fromPhone: true);
      notifyListeners();
      return false;
    }
    if (name == null) return false;
    // It may have finished already (a tiny video), in which case there is nothing to show as running.
    if (lastOutcome != null && _finishedId == id) return true;
    job = DownloadJob(id, name, const DownloadOptions(audioOnly: true), fromPhone: true);
    lastOutcome = null;
    notifyListeners();
    return true;
  }

  String? _playlistUrl;
  Future<PlaylistInfo>? _playlist;

  /// The videos of the playlist at [url], for the "Pick videos" popup. Each link is asked
  /// once (opening the popup again shows the same list straight away); a failed try is
  /// asked again the next time. Waits while the Engine is starting or being updated.
  Future<PlaylistInfo> playlist(String url) {
    final known = _playlist;
    if (known != null && _playlistUrl == url) return known;
    final list = _loadPlaylist(url);
    _playlistUrl = url;
    _playlist = list;
    list.then((_) {}, onError: (Object _) {
      if (identical(_playlist, list)) _playlist = null;
    });
    return list;
  }

  Future<PlaylistInfo> _loadPlaylist(String url) async {
    // First the start-up update: the Engine inside the app is too old for YouTube.
    await _startup.future;
    // An update from Settings replaces the Engine; reading with it meanwhile would fail.
    while (engine == EngineState.updating) {
      final changed = Completer<void>();
      void listener() {
        if (!changed.isCompleted) changed.complete();
      }
      addListener(listener);
      await changed.future;
      removeListener(listener);
    }
    if (engine == EngineState.failed) throw YtdlException('ENGINE', engineMessage);
    return Ytdl.playlist(url);
  }

  /// The id of the job that ended last, so a late "it started" answer doesn't bring it back.
  String? _finishedId;

  Future<void> download(String url, DownloadOptions options) async {
    if (!canDownload) return;
    final j = DownloadJob(DateTime.now().millisecondsSinceEpoch.toString(), url, options);
    job = j;
    lastOutcome = null;
    notifyListeners();

    try {
      // Returns once started; the end arrives as a YtdlDone event.
      await Ytdl.start(
        id: j.id,
        url: url,
        options: options.toArgs(),
        output: options.outputTemplate,
        keepFinished: options.playlist,
        meta: options.toMap(),
      );
    } on YtdlException catch (e) {
      if (job == j) _finish(j.id, YtdlResult(const [], e.message, false));
    }
  }

  /// Picks up a download that's still running, or one that ended while the app was closed.
  Future<void> _reconnect() async {
    final (YtdlRunning?, YtdlDone?) state;
    try {
      state = await Ytdl.current();
    } on YtdlException {
      return;
    }
    final (running, done) = state;
    if (running != null && job == null) {
      final j = DownloadJob(running.progress.id, running.url, DownloadOptions.fromMap(running.meta));
      job = j;
      j.apply(running.progress);
      if (running.cancelling) j.markCancelling();
    } else if (done != null && job == null) {
      _finish(done.id, done.result);
    }
    notifyListeners();
  }

  void _onEvent(YtdlEvent e) {
    switch (e) {
      case YtdlProgress():
        final j = job;
        if (j == null || e.id != j.id) return;
        // The job passes this on to the progress card; nothing else on screen needs it.
        j.apply(e);
      case YtdlShared():
        sharedText.value = e.text;
      case YtdlUpdateProgress():
        // The app's own update; AppUpdater follows these.
        break;
      case YtdlDone():
        _finish(e.id, e.result);
    }
  }

  void _finish(String id, YtdlResult r) {
    if (job != null && job!.id != id) return;
    final url = job?.url;
    final fromPhone = job?.fromPhone ?? false;
    _finishedId = id;
    job = null;
    lastOutcome = JobOutcome(
      files: r.files,
      error: r.error,
      canceled: r.canceled,
      url: url,
      retried: r.retried,
      fromPhone: fromPhone,
    );
    // The Engine was updated during the download (the site had refused the first try).
    final v = r.engineVersion;
    if (v != null) {
      version = v;
      engineMessage = 'Engine $v';
    }
    Ytdl.clearFinished(id);
    if (r.files.isNotEmpty) libraryChanged.value++;
    notifyListeners();
  }

  Future<void> cancel() async {
    final j = job;
    if (j == null || j.cancelling) return;
    j.markCancelling();
    await Ytdl.cancel(j.id);
  }

  void clearOutcome() {
    lastOutcome = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _eventSub.cancel();
    sharedText.dispose();
    libraryChanged.dispose();
    super.dispose();
  }
}
