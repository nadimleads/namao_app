import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Keeps the folders of lib/ meaning what they say (see "Layout" in README.md).
void main() {
  const package = 'package:videodownloader/';

  /// Every Dart file under [folder], with the project files it imports.
  Map<String, List<String>> importsUnder(String folder) {
    final result = <String, List<String>>{};
    final files = Directory(folder).listSync(recursive: true).whereType<File>();
    for (final file in files.where((f) => f.path.endsWith('.dart'))) {
      final path = file.path.replaceAll(r'\', '/');
      result[path] = [
        for (final line in file.readAsLinesSync())
          if (line.startsWith('import ')) line.split("'")[1],
      ];
    }
    return result;
  }

  test('lib/ has the four folders and main.dart, nothing loose', () {
    final names = [
      for (final e in Directory('lib').listSync())
        e.path.replaceAll(r'\', '/').split('/').last,
    ]..sort();
    expect(names, ['app', 'engine', 'features', 'main.dart', 'widgets']);
  });

  test('files inside lib/ import each other by package path', () {
    for (final MapEntry(key: file, value: imports) in importsUnder('lib').entries) {
      for (final uri in imports) {
        expect(
          uri.startsWith('dart:') || uri.startsWith('package:'),
          isTrue,
          reason: '$file imports "$uri"; write it as $package…',
        );
      }
    }
  });

  test('the engine has no screens in it', () {
    for (final MapEntry(key: file, value: imports) in importsUnder('lib/engine').entries) {
      for (final uri in imports) {
        final ok = uri.startsWith('dart:') ||
            uri == 'package:flutter/foundation.dart' ||
            uri == 'package:flutter/services.dart' ||
            uri.startsWith('${package}engine/');
        expect(ok, isTrue, reason: '$file imports $uri');
      }
    }
  });

  test('shared widgets do not depend on a feature', () {
    for (final MapEntry(key: file, value: imports) in importsUnder('lib/widgets').entries) {
      for (final uri in imports) {
        expect(uri.startsWith('${package}features/'), isFalse, reason: '$file imports $uri');
      }
    }
  });

  test('a feature does not reach into another feature', () {
    for (final MapEntry(key: file, value: imports) in importsUnder('lib/features').entries) {
      final feature = file.split('/')[2];
      for (final uri in imports.where((u) => u.startsWith('${package}features/'))) {
        expect(
          uri.startsWith('${package}features/$feature/'),
          isTrue,
          reason: '$file ($feature) imports $uri',
        );
      }
    }
  });

  test('tests are filed the way lib/ is', () {
    final entries = Directory('test').listSync();
    final loose = [
      for (final f in entries.whereType<File>()) f.path.replaceAll(r'\', '/'),
    ];
    expect(loose, isEmpty, reason: 'put each test in the folder of what it tests');
    for (final dir in entries.whereType<Directory>()) {
      final name = dir.path.replaceAll(r'\', '/').split('/').last;
      // test/support holds helpers for the tests themselves.
      if (name == 'support') continue;
      expect(Directory('lib/$name').existsSync(), isTrue, reason: 'test/$name has no lib/$name');
    }
  });
}
