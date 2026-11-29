

/// The choices from yt-download.ps1, and the yt-dlp arguments they turn into.
class DownloadOptions {
  const DownloadOptions({
    this.audioOnly = false,
    this.maxHeight = 0,
    this.subtitles = false,
    this.playlist = false,
    this.playlistItems,
  });

  /// MP3 instead of MP4 video.
  final bool audioOnly;

  /// Highest video height (1080, 720, 480), or 0 for best available.
  final int maxHeight;

  /// Embed English subtitles (video only).
  final bool subtitles;

  /// The playlist instead of only this video.
  final bool playlist;

  /// Which videos of the playlist, by their place in it ("1-3,7"; made by [positionsText]
  /// from the ones ticked in the "Pick videos" popup). Null means all of them. Only used
  /// with [playlist]; see [playlistItemsOk].
  final String? playlistItems;

  /// True when the whole playlist is wanted, or the list of videos can be used.
  bool get playlistItemsOk => playlistItems == null || parsePlaylistItems(playlistItems!) != null;

  /// The places in the playlist of the picked videos ("1-3,7" → {1, 2, 3, 7}); empty when
  /// the whole playlist is wanted.
  Set<int> get playlistPositions {
    final items = playlistItems == null ? null : parsePlaylistItems(playlistItems!);
    if (items == null) return {};
    final out = <int>{};
    for (final part in items.split(',')) {
      final ends = part.split(':'); // "5" or "5:7"
      for (var n = int.parse(ends.first); n <= int.parse(ends.last); n++) {
        out.add(n);
      }
    }
    return out;
  }

  /// Picked places in the playlist as a short list for [playlistItems]: {7, 1, 2, 3} → "1-3,7".
  static String positionsText(Iterable<int> positions) {
    final sorted = positions.toSet().toList()..sort();
    final out = <String>[];
    var i = 0;
    while (i < sorted.length) {
      var j = i;
      while (j + 1 < sorted.length && sorted[j + 1] == sorted[j] + 1) {
        j++;
      }
      out.add(j == i ? '${sorted[i]}' : '${sorted[i]}-${sorted[j]}');
      i = j + 1;
    }
    return out.join(',');
  }

  /// Turns what the user typed into yt-dlp's `--playlist-items` value: "5-7, 9" → "5:7,9".
  /// Numbers are positions in the playlist, starting at 1; commas or spaces separate them
  /// and a dash makes a range. Returns null when it isn't a usable list.
  static String? parsePlaylistItems(String text) {
    final parts = text
        .replaceAll(RegExp(r'[–—]|\bto\b', caseSensitive: false), '-')
        .replaceAll(RegExp(r'\s*-\s*'), '-')
        .split(RegExp(r'[,;\s]+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return null;
    final out = <String>[];
    for (final part in parts) {
      final m = RegExp(r'^(\d{1,5})(?:-(\d{1,5}))?$').firstMatch(part);
      if (m == null) return null;
      final from = int.parse(m.group(1)!);
      final to = m.group(2) == null ? null : int.parse(m.group(2)!);
      if (from < 1 || (to != null && to < from)) return null;
      out.add(to == null || to == from ? '$from' : '$from:$to');
    }
    return out.join(',');
  }

  static const qualities = [0, 1080, 720, 480];

  /// The chosen videos are kept only while it stays a playlist download.
  DownloadOptions copyWith({bool? audioOnly, int? maxHeight, bool? subtitles, bool? playlist}) =>
      DownloadOptions(
        audioOnly: audioOnly ?? this.audioOnly,
        maxHeight: maxHeight ?? this.maxHeight,
        subtitles: subtitles ?? this.subtitles,
        playlist: playlist ?? this.playlist,
        playlistItems: (playlist ?? this.playlist) ? playlistItems : null,
      );

  /// The playlist, with only these videos ([items], e.g. "1-3,7"), or all of them when null.
  DownloadOptions withPlaylistItems(String? items) => DownloadOptions(
        audioOnly: audioOnly,
        maxHeight: maxHeight,
        subtitles: subtitles,
        playlist: true,
        playlistItems: items,
      );

  /// For handing to the engine and getting back if the app reopens mid-download.
  Map<String, Object?> toMap() => {
        'audioOnly': audioOnly,
        'maxHeight': maxHeight,
        'subtitles': subtitles,
        'playlist': playlist,
        if (playlist && playlistItems != null) 'playlistItems': playlistItems,
      };

  factory DownloadOptions.fromMap(Map<String, Object?> m) => DownloadOptions(
        audioOnly: m['audioOnly'] == true,
        maxHeight: (m['maxHeight'] as num?)?.toInt() ?? 0,
        subtitles: m['subtitles'] == true,
        playlist: m['playlist'] == true,
        playlistItems: m['playlist'] == true ? m['playlistItems'] as String? : null,
      );

  /// yt-dlp's -o template, relative to the download folder.
  /// Titles are cut to 150 bytes: very long titles break some file systems.
  String get outputTemplate => playlist
      ? '%(playlist_title).100B/%(playlist_index)03d - %(title).150B.%(ext)s'
      : '%(title).150B.%(ext)s';

  List<String> toArgs() {
    final args = <String>[];

    if (playlist) {
      // --ignore-errors: skip private/deleted videos instead of stopping the whole playlist.
      args.addAll(['--yes-playlist', '--ignore-errors']);
      // Only some of its videos. The files keep their place in the playlist in their names.
      final items = playlistItems == null ? null : parsePlaylistItems(playlistItems!);
      if (items != null) args.addAll(['--playlist-items', items]);
    } else {
      args.add('--no-playlist');
    }

    if (audioOnly) {
      args.addAll([
        '-x', '--audio-format', 'mp3', '--audio-quality', '0',
        '--embed-thumbnail',
        // Title/artist tags, so music players show proper names.
        '--embed-metadata',
      ]);
    } else {
      if (maxHeight > 0) {
        // Falls back to best available if the video has nothing at or below that height.
        args.addAll(['-f', 'bv*[height<=$maxHeight]+ba/b[height<=$maxHeight]/bv*+ba/b']);
      } else {
        args.addAll(['-f', 'bv*+ba/b']);
      }
      // Prefer H.264 video + AAC audio: YouTube's "best" is often AV1/VP9 + Opus, which
      // plays on a PC but shows black / 00:00 in many phone players (found on a moto g57).
      // H.264 tops out at 1080p on YouTube; other codecs are still used when there's no H.264.
      args.addAll(['-S', 'vcodec:h264,res,acodec:aac']);
      args.addAll(['--merge-output-format', 'mp4']);
      if (subtitles) {
        // Real subtitles first, auto-generated ones if none exist. Exact English codes only:
        // "en.*" also matches dozens of auto-translations and YouTube rate-limits that.
        // --ignore-errors keeps the video if a subtitle fails to download.
        args.addAll([
          '--write-subs', '--write-auto-subs',
          '--sub-langs', 'en,en-US,en-GB,en-orig',
          '--convert-subs', 'srt', '--embed-subs',
          if (!playlist) '--ignore-errors',
        ]);
      }
    }
    return args;
  }

  /// e.g. "Video · 1080p · no subtitles · whole playlist"
  String get summary {
    final parts = <String>[];
    if (audioOnly) {
      parts.add('Audio only (MP3)');
    } else {
      parts.add('Video (MP4)');
      parts.add(maxHeight > 0 ? '${maxHeight}p' : 'best quality');
      parts.add(subtitles ? 'English subtitles' : 'no subtitles');
    }
    if (playlist) {
      final items = playlistItems == null ? null : parsePlaylistItems(playlistItems!);
      parts.add(items == null ? 'whole playlist' : 'playlist videos ${items.replaceAll(':', '-')}');
    }
    return parts.join(' · ');
  }
}

/// Picks the link out of pasted or shared text, which often has other words around it
/// (e.g. "Watch this! https://youtu.be/abc"). Returns the trimmed text if there's no link.
String extractLink(String text) =>
    RegExp(r'https?://\S+').firstMatch(text)?.group(0) ?? text.trim();

/// What kind of link this is, for showing the playlist choice.
enum LinkKind { none, single, videoInPlaylist, playlistOnly }

LinkKind classifyLink(String text) {
  final url = text.trim();
  if (url.isEmpty) return LinkKind.none;
  final hasList = RegExp(r'[?&]list=').hasMatch(url);
  if (!hasList) return LinkKind.single;
  final hasVideo = RegExp(r'[?&]v=|youtu\.be/|/shorts/').hasMatch(url);
  return hasVideo ? LinkKind.videoInPlaylist : LinkKind.playlistOnly;
}
