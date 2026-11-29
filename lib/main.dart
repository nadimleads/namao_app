import 'package:flutter/material.dart';
import 'package:videodownloader/app/app.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/app_updater.dart';
import 'package:videodownloader/engine/download_controller.dart';

Future<void> main() async {
  // The controller talks to Android right away, which only works after this.
  // Without it the engine never leaves "Preparing engine…" (found on the emulator, v5).
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeChoice.load();
  // Asks GitHub once whether a newer version of the app is out (the Update button in the home page header).
  final updater = AppUpdater(currentVersion: AppInfo.version, repo: AppInfo.releaseRepo)..check();
  runApp(NamaoApp(controller: DownloadController(), updater: updater));
}
