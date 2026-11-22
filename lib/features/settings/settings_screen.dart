import 'package:flutter/material.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/download_controller.dart';
import 'package:videodownloader/engine/ytdl.dart';
import 'package:videodownloader/features/settings/about_screen.dart';
import 'package:videodownloader/features/settings/support_card.dart';
import 'package:videodownloader/features/settings/widgets/engine_card.dart';
import 'package:videodownloader/features/settings/widgets/glow_card.dart';
import 'package:videodownloader/features/settings/widgets/group_card.dart';
import 'package:videodownloader/widgets/pill_row.dart';
import 'package:videodownloader/widgets/section_label.dart';

/// App settings: theme, about, where files go, the engine and support.
/// (What to download is on the main screen.)
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller, this.onOpenFiles});

  final DownloadController controller;

  /// Switches to the Downloaded Files tab.
  final VoidCallback? onOpenFiles;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _update() async {
    final message = await widget.controller.update();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Sends the installed app (APK) to a friend through WhatsApp, Bluetooth, etc.
  Future<void> _shareApp() async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(content: Text('Preparing the app to share…')),
    );
    try {
      await Ytdl.shareApp();
      messenger.hideCurrentSnackBar();
    } on YtdlException catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  /// The bug / idea form, as a floating popup in the middle of the screen.
  /// (A Dialog moves up by itself when the keyboard opens.)
  void _openSupport() {
    showDialog<void>(
      context: context,
      builder: (popup) => Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: SingleChildScrollView(
          child: SupportCard(
            engineVersion: widget.controller.version,
            onSent: () => Navigator.of(popup).pop(),
            onClose: () => Navigator.of(popup).pop(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            const SectionLabel('App Appearance'),
            ValueListenableBuilder<ThemeMode>(
              valueListenable: ThemeChoice.mode,
              builder: (context, mode, _) => PillRow<ThemeMode>(
                values: const [
                  ThemeMode.system,
                  ThemeMode.light,
                  ThemeMode.dark,
                ],
                selected: mode,
                label: (m) => switch (m) {
                  ThemeMode.system => 'System',
                  ThemeMode.light => 'Light',
                  ThemeMode.dark => 'Dark',
                },
                onSelected: ThemeChoice.set,
              ),
            ),
            const SizedBox(height: 24),
            const SectionLabel('About'),
            GlowCard(
              colors: const [Color(0xFF34D399), Color(0xFFD1FAE5)],
              foreground: const Color(0xFF064E3B),
              icon: Icons.waving_hand_rounded,
              title: 'About the App',
              subtitle: 'A hello from Nadim, and what Namao can download',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
              ),
            ),
            const SizedBox(height: 24),
            const SectionLabel('Saved Location'),
            GlowCard(
              colors: const [Color(0xFFFACC15), Color(0xFFFEF3C7)],
              foreground: const Color(0xFF422006),
              icon: Icons.folder_rounded,
              title: AppInfo.saveFolderName,
              subtitle: 'Tap to see your Downloaded Files',
              onTap: widget.onOpenFiles,
            ),
            const SizedBox(height: 24),
            const SectionLabel('Engine'),
            ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) =>
                  EngineCard(controller: widget.controller, onUpdate: _update),
            ),
            const SizedBox(height: 24),
            const SectionLabel('Support'),
            GroupCard(
              children: [
                ActionRow(
                  icon: Icons.forum_rounded,
                  title: 'Report a bug or suggest an idea',
                  subtitle: 'Send Nadim a message',
                  onTap: _openSupport,
                ),
                ActionRow(
                  icon: Icons.share_rounded,
                  title: 'Share app',
                  subtitle: 'Send Namao to a friend (WhatsApp, Bluetooth…)',
                  onTap: _shareApp,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
