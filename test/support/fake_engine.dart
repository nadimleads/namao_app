import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stands in for the Android side (YtdlBridge.kt) in tests: it answers the app's channel
/// calls and lets a test send progress and "done" events, as a real download would.
class FakeEngine {
  FakeEngine._();

  static const _methods = MethodChannel('co.nadim.videodownloader/ytdl');
  static const _events = EventChannel('co.nadim.videodownloader/progress');

  /// Every call the app made, in order.
  final calls = <MethodCall>[];

  /// What `getSetting` / `setSetting` read and write.
  final settings = <String, String>{};

  /// What the saved-files list returns.
  List<Map<String, Object?>> library = [];

  /// The video the user "picks" for a conversion; null means they backed out of the picker.
  String? pickedVideo = 'My holiday.mp4';

  /// What `playlist` answers with: the playlist's videos, in order.
  Map<String, Object?> playlist = {
    'title': 'Road trip',
    'entries': [
      {'title': 'Leaving home', 'duration': 195.0},
      {'title': 'The long drive', 'duration': 3725},
      {'title': 'Arriving', 'duration': null},
    ],
  };

  /// The app's newest release on GitHub (`latestRelease`); null means there is none.
  Map<String, Object?>? release;

  /// When set, `installUpdate` answers only once this completes (to see the download meanwhile).
  Completer<void>? installGate;

  /// Set these to make the matching call fail.
  PlatformException? initError;
  PlatformException? startError;
  PlatformException? playlistError;
  PlatformException? updateError;

  /// When set, `showInFolder` fails with it (a phone whose file manager can't open folders).
  PlatformException? showFolderError;

  MockStreamHandlerEventSink? _sink;

  /// Call first in a test. It is taken down again when the test ends.
  static FakeEngine install() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    final engine = FakeEngine._();
    final messenger = binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_methods, engine._answer);
    messenger.setMockStreamHandler(
      _events,
      // Block bodies on purpose: whatever these return is sent back over the channel.
      MockStreamHandler.inline(
        onListen: (_, sink) {
          engine._sink = sink;
        },
        onCancel: (_) {
          engine._sink = null;
        },
      ),
    );
    addTearDown(() {
      messenger.setMockMethodCallHandler(_methods, null);
      messenger.setMockStreamHandler(_events, null);
    });
    return engine;
  }

  /// The names of the calls made so far.
  List<String> get callNames => [for (final c in calls) c.method];

  /// How far the app update's download has got, as YtdlBridge reports it.
  void updateProgress(int percent) => send({'type': 'update', 'percent': percent});

  /// Sends an event to the app, like DownloadRunner does.
  void send(Map<String, Object?> event) => _sink!.success(event);

  void progress(String id, {String title = '', double percent = -1, String line = ''}) => send({
        'type': 'progress',
        'id': id,
        'title': title,
        'item': 0,
        'itemCount': 0,
        'progress': percent,
        'eta': -1,
        'line': line,
      });

  void done(
    String id, {
    List<String> files = const [],
    String? error,
    bool canceled = false,
    bool retried = false,
    String? version,
  }) => send({
    'type': 'done',
    'id': id,
    'files': files,
    'error': error,
    'canceled': canceled,
    'retried': retried,
    'version': version,
  });

  Future<Object?> _answer(MethodCall call) async {
    calls.add(call);
    final args = (call.arguments as Map?)?.cast<String, Object?>() ?? const {};
    switch (call.method) {
      case 'init':
        if (initError != null) throw initError!;
        return {'version': '2025.01.01'};
      case 'update':
        return {'status': 'DONE', 'version': 'yt-dlp 2026.10.26'};
      case 'start':
        if (startError != null) throw startError!;
        return <String, Object?>{};
      case 'convert':
        if (startError != null) throw startError!;
        // null: the user backed out of the picker.
        return pickedVideo == null ? null : <String, Object?>{'name': pickedVideo};
      case 'playlist':
        if (playlistError != null) throw playlistError!;
        return playlist;
      case 'latestRelease':
        return release;
      case 'installUpdate':
        await installGate?.future;
        if (updateError != null) throw updateError!;
        return null;
      case 'current':
        return <String, Object?>{};
      case 'cancel':
        return true;
      case 'getSetting':
        return settings[args['key']];
      case 'setSetting':
        settings[args['key']! as String] = args['value']! as String;
        return null;
      case 'library':
        return library;
      case 'preview':
        return {'image': null, 'duration': 0};
      case 'showInFolder':
        if (showFolderError != null) throw showFolderError!;
        return null;
      default:
        // takeShared, clearFinished, openUrl and the like: nothing to hand back.
        return null;
    }
  }
}
