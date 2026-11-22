import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/engine/download_problem.dart';

/// yt-dlp's messages, as it really words them, turned into plain words.
void main() {
  test('a site that refuses (403) is named, with what to try', () {
    final p = DownloadProblem.explain(
      '[TikTok] 7274264610264386821: Unable to download webpage: HTTP Error 403: Forbidden '
      '(caused by <HTTPError 403: Forbidden>)',
      url: 'https://vt.tiktok.com/ZSpabc/',
    )!;
    expect(p.title, 'TikTok refused this download');
    expect(p.tips.first, contains('Update Engine'));
    expect(p.tips, hasLength(3));
  });

  test('after the app already retried, it does not tell you to update again', () {
    final p = DownloadProblem.explain('HTTP Error 403: Forbidden', url: 'https://www.tiktok.com/x', retried: true)!;
    expect(p.tips.first, contains('already updated the Engine'));
    expect(p.tips.join(' '), isNot(contains('tap Update Engine')));
  });

  test('other common failures', () {
    String? title(String error, [String? url]) => DownloadProblem.explain(error, url: url)?.title;

    expect(
      title('[Instagram] abc: Unable to extract video url; please report this issue on https://github.com/yt-dlp',
          'https://www.instagram.com/reel/abc/'),
      'Instagram changed something the Engine relies on',
    );
    expect(title('[youtube] abc: Private video. Sign in if you\'ve been granted access', 'https://youtu.be/abc'),
        'YouTube wants a login for this one');
    expect(title('[youtube] BaW_jenozKc: This video is unavailable'), "This video isn't available");
    expect(title('Unsupported URL: https://example.com/page'), "This link isn't supported");
    expect(title('HTTP Error 429: Too Many Requests', 'https://x.com/a/status/1'), 'X is asking to slow down');
    expect(title('Unable to download webpage: <urlopen error [Errno 7] No address associated with hostname>'),
        'The connection failed');
    expect(title('[Errno 28] No space left on device'), 'Your phone is full');
    expect(title('Not enough free storage: only 120 MB left. Free up some space and try again.'), 'Your phone is full');
  });

  test('an unknown failure gets no explanation, so the screen shows it as it is', () {
    expect(DownloadProblem.explain('Something nobody has seen before'), isNull);
  });

  test('site names', () {
    expect(DownloadProblem.siteName('https://vt.tiktok.com/ZSpabc/'), 'TikTok');
    expect(DownloadProblem.siteName('https://youtu.be/abc'), 'YouTube');
    expect(DownloadProblem.siteName('https://m.facebook.com/watch?v=1'), 'Facebook');
    expect(DownloadProblem.siteName('https://www.example.org/video'), 'example.org');
    expect(DownloadProblem.siteName(null), 'The site');
    expect(DownloadProblem.siteName('not a link'), 'The site');
  });

  test('converting a video from the phone', () {
    expect(DownloadProblem.explain('This video has no sound')!.title, 'This video has no sound');
    expect(
      DownloadProblem.explain('Could not convert this video: Invalid data found when processing input')!.title,
      "This video couldn't be converted",
    );
  });
}
