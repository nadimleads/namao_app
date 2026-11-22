import 'package:flutter/material.dart';
import 'package:videodownloader/app/app.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/download_controller.dart';

Future<void> main() async {
  // The controller talks to Android right away, which only works after this.
  // Without it the engine never leaves "Preparing engine…" (found on the emulator, v5).
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeChoice.load();
  runApp(NamaoApp(controller: DownloadController()));
}
