import 'package:flutter/material.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/app/app_shell.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/app/intro_splash.dart';
import 'package:videodownloader/engine/app_updater.dart';
import 'package:videodownloader/engine/download_controller.dart';

/// The app itself: its name, the light and dark themes, and the first page.
class NamaoApp extends StatelessWidget {
  const NamaoApp({super.key, required this.controller, this.updater});

  final DownloadController controller;

  /// Newer versions of the app itself; without it no update is offered.
  final AppUpdater? updater;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeChoice.mode,
      builder: (context, mode, _) => MaterialApp(
        title: AppInfo.name,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        // Keeps every page, popup and sheet clear of the status bar, the phone's
        // nav bar and camera cutouts. The strips around it get the page colour.
        builder: (context, child) => ColoredBox(
          color: Theme.of(context).colorScheme.surface,
          child: SafeArea(child: child ?? const SizedBox.shrink()),
        ),
        home: IntroSplash(child: AppShell(controller: controller, updater: updater)),
      ),
    );
  }
}
