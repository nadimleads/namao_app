/// Facts about the app that are shown in more than one place.
abstract final class AppInfo {
  static const name = 'Namao';

  /// Keep in step with `version:` in pubspec.yaml (a test checks this).
  static const version = '1.0.0';

  static const tagline = 'Video and audio downloading app';

  static const developer = 'Nadim N Zubary';
  static const developerUrl = 'https://github.com/nadimleads';

  /// Where the bug / idea form sends its email.
  static const supportEmail = 'nadim.rbssoft@gmail.com';

  /// Where finished files go, as a path and as people read it. The folder itself is
  /// made on the Android side (FileSaver.kt); these are only the words on screen.
  static const saveFolder = 'Download/Video Downloader/';
  static const saveFolderName = 'Download / Video Downloader';
}
