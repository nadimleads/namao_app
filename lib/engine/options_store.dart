import 'dart:convert';

import 'package:videodownloader/engine/download_options.dart';
import 'package:videodownloader/engine/ytdl.dart';

/// Remembers the choices used last time (format, quality, subtitles), so the app starts
/// with them. The playlist choice isn't kept: it's asked for each link, like in the script.
abstract final class OptionsStore {
  static const _key = 'options';

  /// The saved choices; null when there are none yet or they can't be read.
  static Future<DownloadOptions?> load() async {
    try {
      final saved = await Ytdl.getSetting(_key);
      if (saved == null) return null;
      return DownloadOptions.fromMap(
        Map<String, Object?>.from(jsonDecode(saved) as Map),
      );
    } on Exception {
      return null;
    }
  }

  static void save(DownloadOptions options) {
    Ytdl.setSetting(
      _key,
      jsonEncode(options.copyWith(playlist: false).toMap()),
    ).catchError((_) {});
  }
}
