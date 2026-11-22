// Draws the launcher icon PNGs that Android 7 uses (android/app/src/main/res/mipmap-*dpi),
// from the same mark the app shows (AppMarkPainter). Android 8 and newer use the vector
// files in res/drawable instead.
//
// Run it from the project folder after changing the mark:
//
//   flutter test tool/launcher_icons.dart
//
// It is a test file only because that is the simplest way to draw with Flutter on a PC.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/widgets/app_logo.dart';

/// Folder name -> icon size in pixels.
const sizes = {
  'mipmap-mdpi': 48,
  'mipmap-hdpi': 72,
  'mipmap-xhdpi': 96,
  'mipmap-xxhdpi': 144,
  'mipmap-xxxhdpi': 192,
};

void main() {
  testWidgets('draw the launcher icons', (tester) async {
    for (final MapEntry(key: folder, value: size) in sizes.entries) {
      final key = GlobalKey();
      await tester.pumpWidget(
        Center(
          child: RepaintBoundary(
            key: key,
            child: SizedBox.square(
              dimension: 192,
              // A rounded square with a small margin, like the launcher's own shape.
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: AppTheme.accent,
                    borderRadius: BorderRadius.circular(42),
                  ),
                  child: const CustomPaint(
                    painter: AppMarkPainter(window: 78),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: size / 192);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('android/app/src/main/res/$folder/ic_launcher.png');
        file.writeAsBytesSync(png!.buffer.asUint8List());
        // ignore: avoid_print
        print('${file.path}: ${image.width} x ${image.height}');
      });
    }
  });
}
