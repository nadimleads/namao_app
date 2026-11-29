import 'package:flutter/services.dart';

/// Something from the Android side: a [YtdlProgress], a [YtdlDone], a [YtdlShared] or a
/// [YtdlUpdateProgress].
sealed class YtdlEvent {
  YtdlEvent(this.id);

  /// The download it belongs to ('' for [YtdlShared] and [YtdlUpdateProgress]).
  final String id;

  static YtdlEvent parse(Map<String, Object?> m) => switch (m['type']) {
        'shared' => YtdlShared((m['text'] as String?) ?? ''),
        'done' => YtdlDone(m['id'] as String, YtdlResult.fromMap(m)),
        'update' => YtdlUpdateProgress((m['percent'] as num?)?.toInt() ?? -1),
        _ => YtdlProgress.fromMap(m),
      };
}

/// How far the download of a new version of the app has got: 0-100, or -1 when its size
/// isn't known.
class YtdlUpdateProgress extends YtdlEvent {
  YtdlUpdateProgress(this.percent) : super('');

  final int percent;
}

/// The newest release of the app on GitHub, with its APK.
class AppRelease {
  AppRelease({required this.version, required this.apkUrl, this.notes = '', this.size = 0, this.page = ''});

  factory AppRelease.fromMap(Map<String, Object?> m) => AppRelease(
        version: ((m['tag'] as String?) ?? '').trim().replaceFirst(RegExp('^[vV]'), ''),
        apkUrl: (m['apk'] as String?) ?? '',
        notes: (m['notes'] as String?) ?? '',
        size: (m['size'] as num?)?.toInt() ?? 0,
        page: (m['page'] as String?) ?? '',
      );

  /// "1.1.0": the release's tag ("v1.1.0") without its v.
  final String version;
  final String apkUrl;

  /// What the release says about itself.
  final String notes;

  /// The APK's size in bytes (0 when not known).
  final int size;

  /// The release's page on GitHub.
  final String page;
}

/// Where the download stands, sent with every line yt-dlp prints.
class YtdlProgress extends YtdlEvent {
  YtdlProgress(
    super.id, {
    this.title = '',
    this.item = 0,
    this.itemCount = 0,
    this.percent = -1,
    this.etaSeconds = -1,
    this.line = '',
  });

  factory YtdlProgress.fromMap(Map<String, Object?> m) => YtdlProgress(
        m['id'] as String,
        title: (m['title'] as String?) ?? '',
        item: (m['item'] as num?)?.toInt() ?? 0,
        itemCount: (m['itemCount'] as num?)?.toInt() ?? 0,
        percent: (m['progress'] as num?)?.toDouble() ?? -1,
        etaSeconds: (m['eta'] as num?)?.toInt() ?? -1,
        line: (m['line'] as String?) ?? '',
      );

  /// The video's title ('' until yt-dlp names the file).
  final String title;

  /// Position in the playlist; [itemCount] is 0 when it isn't a playlist.
  final int item;
  final int itemCount;

  /// 0-100, or negative when there's no percentage yet.
  final double percent;
  final int etaSeconds;

  /// yt-dlp's output line.
  final String line;
}

/// Another app shared [text] (usually a link) into this one.
class YtdlShared extends YtdlEvent {
  YtdlShared(this.text) : super('');

  final String text;
}

/// The download finished (or failed, or was cancelled).
class YtdlDone extends YtdlEvent {
  YtdlDone(super.id, this.result);

  final YtdlResult result;
}

/// What a download produced. [files] are paths relative to Download/Video Downloader/.
/// A playlist can have both files and an [error] (some items failed).
class YtdlResult {
  YtdlResult(this.files, this.error, this.canceled, {this.retried = false, this.engineVersion});

  factory YtdlResult.fromMap(Map<String, Object?> m) => YtdlResult(
        List<String>.from(m['files'] as List? ?? const []),
        m['error'] as String?,
        m['canceled'] == true,
        retried: m['retried'] == true,
        engineVersion: Ytdl.cleanVersion(m['version']),
      );

  final List<String> files;
  final String? error;
  final bool canceled;

  /// The site refused, so the app updated the Engine and tried again by itself.
  final bool retried;

  /// The Engine's version, when it changed during the download (see [retried]).
  final String? engineVersion;
}

/// A download that was already running when the app opened.
class YtdlRunning {
  YtdlRunning(this.progress, this.url, this.meta, this.cancelling);

  /// Where it stands right now.
  final YtdlProgress progress;
  final String url;
  final Map<String, Object?> meta;
  final bool cancelling;
}

/// A playlist's videos, read without downloading any of them (for picking some).
class PlaylistInfo {
  PlaylistInfo(this.title, this.entries);

  factory PlaylistInfo.fromMap(Map<String, Object?> m) {
    final raw = m['entries'] as List? ?? const [];
    return PlaylistInfo((m['title'] as String?) ?? '', [
      for (var i = 0; i < raw.length; i++)
        PlaylistEntry.fromMap(i + 1, Map<String, Object?>.from(raw[i] as Map)),
    ]);
  }

  /// The playlist's name ('' when the site doesn't give one).
  final String title;

  /// In playlist order.
  final List<PlaylistEntry> entries;
}

/// One video of a [PlaylistInfo].
class PlaylistEntry {
  const PlaylistEntry(this.position, this.title, {this.duration});

  factory PlaylistEntry.fromMap(int position, Map<String, Object?> m) {
    final seconds = (m['duration'] as num?)?.toDouble();
    return PlaylistEntry(
      position,
      (m['title'] as String?) ?? '',
      duration: seconds == null || seconds <= 0 ? null : Duration(milliseconds: (seconds * 1000).round()),
    );
  }

  /// Its place in the playlist, from 1: the number the download picks it by, and the one
  /// its file name starts with ("005 - …").
  final int position;

  /// '' when the site didn't say.
  final String title;
  final Duration? duration;
}

/// A file in Download/Video Downloader/ (or one of its playlist folders).
class LibraryItem {
  LibraryItem({
    required this.uri,
    required this.name,
    required this.folder,
    required this.size,
    required this.date,
    required this.mime,
  });

  factory LibraryItem.fromMap(Map<String, Object?> m) => LibraryItem(
        uri: m['uri'] as String,
        name: m['name'] as String,
        folder: (m['folder'] as String?) ?? '',
        size: (m['size'] as num?)?.toInt() ?? 0,
        date: DateTime.fromMillisecondsSinceEpoch((m['date'] as num?)?.toInt() ?? 0),
        mime: (m['mime'] as String?) ?? '',
      );

  final String uri;
  final String name;

  /// The playlist folder it's in, or '' for single downloads.
  final String folder;
  final int size;
  final DateTime date;
  final String mime;

  bool get isAudio => mime.startsWith('audio/') || name.toLowerCase().endsWith('.mp3');

  bool get isVideo =>
      !isAudio && (mime.startsWith('video/') || RegExp(r'\.(mp4|mkv|webm|mov)$').hasMatch(name.toLowerCase()));

  /// "MP3", "MP4", "SRT": the end of the file's name, in capitals.
  String get format {
    final dot = name.lastIndexOf('.');
    return dot > 0 && dot < name.length - 1 ? name.substring(dot + 1).toUpperCase() : '';
  }
}

/// A thumbnail (video frame or cover art) and the length of a file.
class LibraryPreview {
  LibraryPreview(this.image, this.duration);

  final Uint8List? image;
  final Duration duration;
}

/// Thrown when a download or update fails. [code] is e.g. CANCELED, YTDLP, PERMISSION.
class YtdlException implements Exception {
  YtdlException(this.code, this.message);

  final String code;
  final String message;

  bool get cancelled => code == 'CANCELED';

  @override
  String toString() => message;
}

/// Dart side of the Kotlin bridge in android/.../YtdlBridge.kt.
class Ytdl {
  Ytdl._();

  static const _methods = MethodChannel('co.nadim.videodownloader/ytdl');
  static const _events = EventChannel('co.nadim.videodownloader/progress');

  static final Stream<YtdlEvent> events = _events
      .receiveBroadcastStream()
      .map((e) => YtdlEvent.parse(Map<String, Object?>.from(e as Map)));

  /// Unpacks the engine on first run. Returns the yt-dlp version.
  static Future<String?> init() => _call<String?>('init', null, (m) => _version(m['version']));

  /// Updates yt-dlp from GitHub. Returns (alreadyUpToDate, version).
  static Future<(bool, String?)> update() => _call('update', null,
      (m) => (m['status'] == 'ALREADY_UP_TO_DATE', _version(m['version'])));

  /// Starts downloading [url] in the background with extra yt-dlp [options], using the
  /// -o template [output] (relative; may contain a sub folder). Files end up in
  /// Download/Video Downloader/. The result arrives on [events] as a [YtdlDone].
  /// With [keepFinished], files that completed are kept even when the run is
  /// cancelled or partly fails (used for playlists). [meta] is handed back by
  /// [current] if the app is reopened while it runs.
  static Future<void> start({
    required String id,
    required String url,
    required List<String> options,
    required String output,
    bool keepFinished = false,
    Map<String, Object?> meta = const {},
  }) =>
      _call('start', {
        'id': id,
        'url': url,
        'options': options,
        'output': output,
        'keepFinished': keepFinished,
        'meta': meta,
      }, (_) {});

  /// The videos of the playlist at [url], by name and length. Nothing is downloaded.
  static Future<PlaylistInfo> playlist(String url) =>
      _call('playlist', {'url': url}, PlaylistInfo.fromMap);

  /// Lets the user pick a video on the phone and starts making an MP3 from it, under [id].
  /// Returns the video's file name, or null when the user backed out of the picker.
  /// Progress and the result arrive on [events], as for a download.
  static Future<String?> convert(String id) => _call('convert', {'id': id}, (m) => m['name'] as String?);

  /// The download running now and/or a result the screen hasn't shown yet
  /// (it may have finished while the app was closed).
  static Future<(YtdlRunning?, YtdlDone?)> current() => _call('current', null, (m) {
        YtdlRunning? running;
        final j = m['job'];
        if (j is Map) {
          final jm = Map<String, Object?>.from(j);
          running = YtdlRunning(
            YtdlProgress.fromMap(jm),
            jm['url'] as String,
            Map<String, Object?>.from(jm['meta'] as Map? ?? const {}),
            jm['cancelling'] == true,
          );
        }
        final f = m['finished'];
        final done = f is Map ? YtdlEvent.parse(Map<String, Object?>.from(f)) as YtdlDone : null;
        return (running, done);
      });

  /// Tells the engine the screen has shown this result.
  static Future<void> clearFinished(String id) => _invoke('clearFinished', {'id': id});

  static Future<bool> cancel(String id) async =>
      await _invoke<bool>('cancel', {'id': id}) ?? false;

  /// Text another app shared into this one before the screen was listening, if any.
  static Future<String?> takeShared() => _invoke<String>('takeShared');

  /// Small values the app remembers between starts (e.g. the last options).
  static Future<String?> getSetting(String key) => _invoke<String>('getSetting', {'key': key});

  static Future<void> setSetting(String key, String value) =>
      _invoke('setSetting', {'key': key, 'value': value});

  /// The newest release of the app in the GitHub repo [repo] ("owner/name"), or null when it
  /// has none with an APK (or the repo is still private).
  static Future<AppRelease?> latestRelease(String repo) =>
      _call('latestRelease', {'repo': repo}, (m) => m.isEmpty ? null : AppRelease.fromMap(m));

  /// Downloads the new version at [apkUrl] and opens Android's installer; returns once it is
  /// open (the person taps Install there). Progress arrives on [events] as [YtdlUpdateProgress].
  static Future<void> installUpdate(String apkUrl) => _call('installUpdate', {'url': apkUrl}, (_) {});

  /// Opens a web page in the phone's browser.
  static Future<void> openUrl(String url) => _call('openUrl', {'url': url}, (_) {});

  /// Opens the email app with a message to [to] ready to send. The phone model is added.
  static Future<void> sendEmail(String to, String subject, String body) =>
      _call('sendEmail', {'to': to, 'subject': subject, 'body': body}, (_) {});

  /// Shares the installed app's APK (WhatsApp, Bluetooth, …).
  static Future<void> shareApp() => _call('shareApp', null, (_) {});

  /// The saved files, newest first.
  static Future<List<LibraryItem>> library() async {
    try {
      final raw = await _methods.invokeListMethod<Object?>('library') ?? const [];
      return [for (final m in raw) LibraryItem.fromMap(Map<String, Object?>.from(m as Map))];
    } on PlatformException catch (e) {
      throw YtdlException(e.code, e.message ?? e.code);
    }
  }

  static Future<LibraryPreview> preview(String uri) => _call(
      'preview',
      {'uri': uri},
      (m) => LibraryPreview(
            m['image'] as Uint8List?,
            Duration(milliseconds: (m['duration'] as num?)?.toInt() ?? 0),
          ));

  static Future<void> openFile(LibraryItem f) => _call('openFile', {'uri': f.uri, 'mime': f.mime}, (_) {});

  /// Opens the phone's file manager at the folder [f] is in. Throws `NO_APP` when it can't.
  static Future<void> showInFolder(LibraryItem f) => showFolder(f.folder);

  /// Opens the phone's file manager at Download/Video Downloader/[folder] ('' for the folder itself).
  static Future<void> showFolder(String folder) => _call('showInFolder', {'folder': folder}, (_) {});

  static Future<void> shareFile(LibraryItem f) => _call('shareFile', {'uri': f.uri, 'mime': f.mime}, (_) {});

  /// False when the person said no to Android's delete dialog.
  static Future<bool> deleteFile(LibraryItem f) async {
    try {
      return await _methods.invokeMethod<bool>('deleteFile', {'uri': f.uri}) ?? false;
    } on PlatformException catch (e) {
      throw YtdlException(e.code, e.message ?? e.code);
    }
  }

  /// After an update the library reports "yt-dlp 2026.10.26"; keep just the number.
  static String? cleanVersion(Object? raw) => _version(raw);

  static String? _version(Object? raw) => (raw as String?)?.replaceFirst(RegExp(r'^yt-dlp\s+'), '');

  static Future<T?> _invoke<T>(String method, [Map<String, Object?>? args]) =>
      _methods.invokeMethod<T>(method, args);

  static Future<T> _call<T>(
      String method, Map<String, Object?>? args, T Function(Map<String, Object?>) parse) async {
    try {
      final raw = await _invoke<Map<Object?, Object?>>(method, args);
      return parse(Map<String, Object?>.from(raw ?? const {}));
    } on PlatformException catch (e) {
      throw YtdlException(e.code, e.message ?? e.code);
    }
  }
}
