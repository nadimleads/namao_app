import 'package:flutter/foundation.dart';
import 'package:videodownloader/engine/download_options.dart';
import 'package:videodownloader/engine/ytdl.dart';

/// The download that's running right now, as shown on screen.
///
/// The title, playlist position, percentage and time left are worked out once, in
/// Kotlin (DownloadRunner), which also needs them for the notification. Only what the
/// screen alone shows is read from yt-dlp's output here: the phase, size and speed.
///
/// yt-dlp reports several times a second. The job announces each change itself, so only
/// the progress card listens and redraws; the rest of the page is left alone.
class DownloadJob extends ChangeNotifier {
  DownloadJob(this.id, this.url, this.options, {this.fromPhone = false});

  /// A video on the phone being turned into audio, not a download ([url] is its file name).
  final bool fromPhone;

  final String id;
  final String url;
  final DownloadOptions options;

  String title = '';
  String phase = 'Starting…';
  double percent = -1;
  int eta = -1;
  String? size;
  String? speed;
  int? item;
  int? itemCount;
  bool cancelling = false;

  /// The percentage is worth showing: a file is downloading, or the app itself reports
  /// progress (converting a video from the phone).
  bool get showsPercent => percent >= 0 && !cancelling && (phase == 'Downloading' || _appNote);

  /// The last update was a note from the app itself, not a line from yt-dlp.
  bool _appNote = false;

  static final _stats = RegExp(
      r'^\[download\]\s+[\d.]+% of\s+~?\s*([\d.]+\s*\w+)(?: in [\d:]+)?(?: at\s+([\d.]+\s*\w+/s))?');
  static final _extractor = RegExp(r'^\[\w+(:\w+)?\] ');

  /// Takes in one progress update.
  void apply(YtdlProgress p) {
    if (cancelling) return;

    final inPlaylist = p.itemCount > 0;
    if (inPlaylist && p.item != item) {
      // The next video of a playlist: forget the previous one's numbers.
      size = null;
      speed = null;
      phase = 'Getting video info…';
    }
    item = inPlaylist ? p.item : null;
    itemCount = inPlaylist ? p.itemCount : null;
    title = p.title;
    percent = p.percent;
    eta = p.etaSeconds;

    final line = p.line.trim();
    _appNote = line.startsWith('[app] ');
    final newPhase = phaseFor(line);
    if (newPhase != null) {
      phase = newPhase;
      if (newPhase != 'Downloading') speed = null;
    }
    final stats = _stats.firstMatch(line);
    if (stats != null) {
      phase = 'Downloading';
      size = stats.group(1)?.replaceAll(' ', '');
      speed = stats.group(2)?.replaceAll(' ', '');
    }
    notifyListeners();
  }

  /// Cancel was pressed; the engine is stopping. Later progress updates are ignored.
  void markCancelling() {
    cancelling = true;
    phase = 'Cancelling…';
    notifyListeners();
  }

  /// What yt-dlp is doing, judged from one line of its output; null if the line doesn't say.
  static String? phaseFor(String line) {
    // A note from the app itself (DownloadRunner.kt), e.g. while it updates the Engine to try again.
    if (line.startsWith('[app] ')) return line.substring(6);
    if (line.startsWith('[Merger]')) return 'Merging video and audio…';
    if (line.startsWith('[ExtractAudio]')) return 'Converting to MP3…';
    if (line.startsWith('[EmbedSubtitle]')) return 'Adding subtitles…';
    if (line.startsWith('[EmbedThumbnail]')) return 'Adding cover art…';
    if (line.startsWith('[Metadata]')) return 'Adding tags…';
    if (line.startsWith('[SubtitlesConvertor]')) return 'Converting subtitles…';
    if (line.startsWith('[info] Writing video subtitles') || line.contains('Downloading subtitles')) {
      return 'Downloading subtitles…';
    }
    if (line.startsWith('[download] Destination:')) return 'Downloading';
    if (line.startsWith('[download]') || line.startsWith('[info]')) return null;
    // Lines from a site's extractor, e.g. "[youtube] abc: Downloading webpage".
    if (_extractor.hasMatch(line)) return 'Getting video info…';
    return null;
  }
}

/// How the last download ended.
class JobOutcome {
  JobOutcome({
    required this.files,
    this.error,
    this.canceled = false,
    this.url,
    this.retried = false,
    this.fromPhone = false,
  });

  final List<String> files;
  final String? error;
  final bool canceled;

  /// The link that was tried, when known (it names the site in the failure message).
  final String? url;

  /// The app already updated the Engine and tried again by itself.
  final bool retried;

  /// It was a video on the phone being turned into audio, not a download ([url] is its file name).
  final bool fromPhone;

  /// Nothing was saved and it wasn't cancelled: worth a "Try again".
  bool get failed => error != null && !canceled && files.isEmpty;

  bool get ok => error == null && !canceled && files.isNotEmpty;
}
