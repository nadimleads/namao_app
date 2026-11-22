import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/app/app_info.dart';

/// Rules about the words and numbers the app shows.
void main() {
  // The app says "audio", never "song".
  test('no "song" anywhere in the app text', () {
    final files = Directory('lib').listSync(recursive: true).whereType<File>();
    expect(files, isNotEmpty);
    for (final f in files) {
      expect(
        RegExp(r'\bsongs?\b', caseSensitive: false).hasMatch(f.readAsStringSync()),
        isFalse,
        reason: '${f.path} says "song"; use "audio"',
      );
    }
  });

  test('the version shown in the app is the one in pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'));
    expect(line, startsWith('version: ${AppInfo.version}+'));
  });
}
