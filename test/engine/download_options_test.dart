import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/engine/download_options.dart';

void main() {
  group('DownloadOptions.toArgs matches yt-download.ps1', () {
    test('best video, no subs, single video', () {
      expect(const DownloadOptions().toArgs(), [
        '--no-playlist',
        '-f', 'bv*+ba/b',
        '-S', 'vcodec:h264,res,acodec:aac',
        '--merge-output-format', 'mp4',
      ]);
    });

    test('1080p with subtitles', () {
      final args = const DownloadOptions(maxHeight: 1080, subtitles: true).toArgs();
      expect(args, containsAllInOrder([
        '-f', 'bv*[height<=1080]+ba/b[height<=1080]/bv*+ba/b',
        '-S', 'vcodec:h264,res,acodec:aac',
        '--merge-output-format', 'mp4',
        '--write-subs', '--write-auto-subs', '--sub-langs', 'en,en-US,en-GB,en-orig',
        '--convert-subs', 'srt', '--embed-subs', '--ignore-errors',
      ]));
    });

    test('audio only ignores quality and subtitles', () {
      final args = const DownloadOptions(audioOnly: true, maxHeight: 720, subtitles: true).toArgs();
      expect(args, containsAllInOrder(['-x', '--audio-format', 'mp3', '--audio-quality', '0', '--embed-thumbnail']));
      expect(args, isNot(contains('-f')));
      expect(args, isNot(contains('-S')));
      expect(args, isNot(contains('--embed-subs')));
    });

    test('playlist uses its own folder and skips broken items', () {
      const o = DownloadOptions(playlist: true);
      expect(o.toArgs(), containsAllInOrder(['--yes-playlist', '--ignore-errors']));
      expect(o.outputTemplate, '%(playlist_title).100B/%(playlist_index)03d - %(title).150B.%(ext)s');
    });
  });

  test('classifyLink', () {
    expect(classifyLink(''), LinkKind.none);
    expect(classifyLink('https://www.youtube.com/watch?v=abc'), LinkKind.single);
    expect(classifyLink('https://youtu.be/abc'), LinkKind.single);
    expect(classifyLink('https://www.youtube.com/watch?v=abc&list=PL1'), LinkKind.videoInPlaylist);
    expect(classifyLink('https://youtu.be/abc?list=PL1'), LinkKind.videoInPlaylist);
    expect(classifyLink('https://www.youtube.com/playlist?list=PL1'), LinkKind.playlistOnly);
  });

  test('extractLink picks the link out of shared text', () {
    expect(extractLink('https://youtu.be/abc'), 'https://youtu.be/abc');
    expect(extractLink('  https://youtu.be/abc\n'), 'https://youtu.be/abc');
    expect(extractLink('Watch this! https://youtu.be/abc?si=x via @YouTube'), 'https://youtu.be/abc?si=x');
    expect(extractLink(' not a link '), 'not a link');
  });

  test('options survive being saved and loaded', () {
    const o = DownloadOptions(audioOnly: true, maxHeight: 720, subtitles: true, playlist: true);
    final back = DownloadOptions.fromMap(o.toMap());
    expect(back.toMap(), o.toMap());
    expect(DownloadOptions.fromMap(const {}).toMap(), const DownloadOptions().toMap());
  });

  group('some videos of a playlist', () {
    test('what can be typed', () {
      const parse = DownloadOptions.parsePlaylistItems;
      expect(parse('5-7'), '5:7');
      expect(parse('5,7'), '5,7');
      expect(parse(' 2, 5 ,9 '), '2,5,9');
      expect(parse('5 - 7, 12'), '5:7,12');
      expect(parse('3 8'), '3,8');
      expect(parse('4-4'), '4');
      expect(parse('5 to 7'), '5:7');
      expect(parse('5–7'), '5:7');
    });

    test('what is refused', () {
      const parse = DownloadOptions.parsePlaylistItems;
      for (final bad in ['', '  ', '7-5', '0', '0-3', '5-', '-5', '5--7', 'abc', '5,x', '1-2-3']) {
        expect(parse(bad), isNull, reason: '"$bad"');
      }
    });

    test('the args and the summary', () {
      final o = const DownloadOptions().withPlaylistItems('5-7');
      expect(o.playlist, isTrue);
      expect(o.toArgs(), containsAllInOrder(['--yes-playlist', '--ignore-errors', '--playlist-items', '5:7']));
      expect(o.summary, endsWith('playlist videos 5-7'));
      // The files still go into the playlist's folder, numbered by their place in it.
      expect(o.outputTemplate, startsWith('%(playlist_title)'));

      // The whole playlist has no --playlist-items at all.
      expect(const DownloadOptions(playlist: true).toArgs(), isNot(contains('--playlist-items')));
      expect(const DownloadOptions(playlist: true).summary, endsWith('whole playlist'));
    });

    test('ticked videos become a short list, and back', () {
      expect(DownloadOptions.positionsText({7, 1, 2, 3}), '1-3,7');
      expect(DownloadOptions.positionsText([5]), '5');
      expect(DownloadOptions.positionsText({20, 4, 5, 9, 10, 11}), '4-5,9-11,20');
      final o = const DownloadOptions().withPlaylistItems(DownloadOptions.positionsText({7, 1, 2, 3}));
      expect(o.playlistPositions, {1, 2, 3, 7});
      expect(o.toArgs(), containsAllInOrder(['--playlist-items', '1:3,7']));
      expect(const DownloadOptions(playlist: true).playlistPositions, isEmpty);
    });

    test('the list goes away when it is no longer a playlist download', () {
      final o = const DownloadOptions().withPlaylistItems('5-7');
      expect(o.copyWith(playlist: false).playlistItems, isNull);
      expect(o.copyWith(maxHeight: 720).playlistItems, '5-7');
      // Kept for a reopened app mid-download, never for a single video.
      expect(DownloadOptions.fromMap(o.toMap()).playlistItems, '5-7');
      expect(o.copyWith(playlist: false).toMap().containsKey('playlistItems'), isFalse);
    });
  });
}
