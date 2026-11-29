/// Facts about the app that are shown in more than one place.
abstract final class AppInfo {
  static const name = 'Namao';

  /// Keep in step with `version:` in pubspec.yaml (a test checks this).
  static const version = '1.0.3';

  static const tagline = 'Video and audio downloading app';

  static const developer = 'Nadim N Zubary';
  static const developerUrl = 'https://github.com/nadimleads';

  /// The public repo whose GitHub releases the app updates itself from (the Update button in
  /// the home page header). Until it is public and has a release with an APK attached, no update
  /// shows. A release's tag is its version ("v1.1.0"), which must be higher than [version] here.
  /// Only a test build points it elsewhere: `--dart-define=RELEASE_REPO=owner/name`.
  static const releaseRepo = String.fromEnvironment('RELEASE_REPO', defaultValue: 'nadimleads/namao_app');

  /// The app's public code, and the notes of the version that is installed.
  static const sourceUrl = 'https://github.com/$releaseRepo';
  static const whatsNewUrl = '$sourceUrl/releases/tag/v$version';

  /// Where the bug / idea form sends its email.
  static const supportEmail = 'nadim.rbssoft@gmail.com';

  /// Where finished files go, as a path and as people read it. The folder itself is
  /// made on the Android side (FileSaver.kt); these are only the words on screen.
  static const saveFolder = 'Download/Video Downloader/';
  static const saveFolderName = 'Download / Video Downloader';
}
