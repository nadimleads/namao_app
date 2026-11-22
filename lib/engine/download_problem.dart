/// A failed download, said in plain words: what happened and what to try.
///
/// yt-dlp's own messages ("HTTP Error 403: Forbidden") mean little to most people, so the
/// common ones are recognised here. Anything else gets no explanation ([explain] returns
/// null) and the screen shows the engine's message as it is.
class DownloadProblem {
  const DownloadProblem(this.title, this.tips);

  /// One short line, e.g. "TikTok refused this download".
  final String title;

  /// Things to try, most useful first.
  final List<String> tips;

  /// [error] is the engine's message, [url] the link that was tried (for the site's name)
  /// and [retried] whether the app already updated the Engine and tried again by itself.
  static DownloadProblem? explain(String error, {String? url, bool retried = false}) {
    final site = siteName(url);
    final e = error.toLowerCase();
    bool has(String pattern) => RegExp(pattern).hasMatch(e);

    const otherConnection = 'Switch between Wi-Fi and mobile data, then try again';
    final update = retried
        ? 'The app already updated the Engine and tried again, so this may need a few days'
        : 'Open Settings and tap Update Engine, then try again';

    if (has(r'has no sound')) {
      return const DownloadProblem('This video has no sound', [
        'There is nothing to turn into audio. Pick another video',
      ]);
    }
    if (has(r'could not convert|could not open that video')) {
      return const DownloadProblem("This video couldn't be converted", [
        'It may be damaged or in an unusual format',
        'Check that it plays in your gallery, then try again',
      ]);
    }
    if (has(r'no space left|not enough free storage')) {
      return const DownloadProblem('Your phone is full', [
        'Free up some space, then try again',
      ]);
    }
    if (has(r'unsupported url')) {
      return const DownloadProblem("This link isn't supported", [
        'Open the video itself and share that link',
        "Photos and text posts can't be downloaded",
      ]);
    }
    if (has(r'private|log ?in|sign in|cookies|members[- ]only|not authorized')) {
      return DownloadProblem('$site wants a login for this one', [
        'The app can only save posts that anyone can see',
        'Try another video',
      ]);
    }
    if (has(r'http error 403|forbidden')) {
      return DownloadProblem('$site refused this download', [
        update,
        otherConnection,
        'Try another video: this one may be private or removed',
      ]);
    }
    if (has(r'unable to extract|extraction failed|report this issue|latest version')) {
      return DownloadProblem('$site changed something the Engine relies on', [
        update,
        'Try another video',
      ]);
    }
    if (has(r'http error 404|unavailable|not available|removed|deleted|does not exist|no longer')) {
      return const DownloadProblem("This video isn't available", [
        'It may have been removed, or blocked in your country',
        'Check that the link opens in a browser',
      ]);
    }
    if (has(r'http error 429|too many requests|rate.?limit')) {
      return DownloadProblem('$site is asking to slow down', [
        'Wait a few minutes, then try again',
        otherConnection,
      ]);
    }
    if (has(r'name resolution|timed out|timeout|connection|network is unreachable|no address|ssl')) {
      return const DownloadProblem('The connection failed', [
        'Check that the internet is working, then try again',
        otherConnection,
      ]);
    }
    return null;
  }

  /// "TikTok" from "https://vt.tiktok.com/…"; "The site" when the link isn't known.
  static String siteName(String? url) {
    final host = Uri.tryParse(url?.trim() ?? '')?.host.toLowerCase() ?? '';
    if (host.isEmpty) return 'The site';
    for (final MapEntry(key: part, value: name) in _names.entries) {
      if (host == part || host.endsWith('.$part')) return name;
    }
    return host.replaceFirst(RegExp(r'^(www|m|vm|vt)\.'), '');
  }

  static const _names = {
    'youtube.com': 'YouTube',
    'youtu.be': 'YouTube',
    'tiktok.com': 'TikTok',
    'instagram.com': 'Instagram',
    'facebook.com': 'Facebook',
    'fb.watch': 'Facebook',
    'x.com': 'X',
    'twitter.com': 'X',
    'linkedin.com': 'LinkedIn',
    'vimeo.com': 'Vimeo',
    'dailymotion.com': 'Dailymotion',
    'reddit.com': 'Reddit',
    'soundcloud.com': 'SoundCloud',
  };
}
