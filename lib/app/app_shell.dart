import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/app/floating_nav_bar.dart';
import 'package:videodownloader/app/side_menu.dart';
import 'package:videodownloader/engine/app_updater.dart';
import 'package:videodownloader/engine/download_controller.dart';
import 'package:videodownloader/engine/ytdl.dart';
import 'package:videodownloader/features/download/download_screen.dart';
import 'package:videodownloader/features/files/files_screen.dart';
import 'package:videodownloader/features/settings/about_screen.dart';
import 'package:videodownloader/features/settings/settings_screen.dart';
import 'package:videodownloader/features/settings/support_card.dart';

/// The floating bottom bar and its three tabs: Download, Downloaded Files, Settings.
///
/// A tab is built the first time it is opened, and then keeps its state while you switch.
/// So the app starts with only the Download page, and the saved files aren't read until
/// someone looks at them.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller, this.updater});

  final DownloadController controller;

  /// Newer versions of the app itself, offered on the home page.
  final AppUpdater? updater;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;

  /// The tabs opened so far.
  final _opened = <int>{0};

  DownloadController get _c => widget.controller;

  /// Coming back to the app asks GitHub again for a newer version (see AppUpdater.checkAgain).
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: () => widget.updater?.checkAgain(),
  );

  @override
  void initState() {
    super.initState();
    // A link shared from another app always lands on the Download tab.
    _c.sharedText.addListener(_showDownloadTab);
    _lifecycle; // Starts listening.
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _c.sharedText.removeListener(_showDownloadTab);
    super.dispose();
  }

  void _showDownloadTab() {
    if (_c.sharedText.value != null && _tab != 0) setState(() => _tab = 0);
  }

  void _openAbout() {
    FocusScope.of(context).unfocus();
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const AboutScreen()));
  }

  /// "Convert a video to audio" on the home page: pick a video on the phone; its progress
  /// and result then show there, like a download's.
  Future<void> _convert() async {
    if (_c.job != null) {
      _snack('Wait for the download to finish first');
      return;
    }
    if (_c.engine != EngineState.ready) {
      _snack('The Engine is still getting ready. Try again in a moment');
      return;
    }
    final started = await _c.convertFromPhone();
    if (!mounted) return;
    // Started, or it couldn't start and there is a message to read.
    if (started || _c.lastOutcome?.fromPhone == true) setState(() => _tab = 0);
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  final _scaffold = GlobalKey<ScaffoldState>();

  void _openMenu() {
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();
    _scaffold.currentState?.openDrawer();
  }

  /// A side menu row: the menu closes first, then [action] runs.
  VoidCallback _fromMenu(void Function() action) => () {
    _scaffold.currentState?.closeDrawer();
    action();
  };

  Future<void> _openUrl(String url) async {
    try {
      await Ytdl.openUrl(url);
    } on YtdlException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _checkForUpdate() async {
    final updater = widget.updater;
    if (updater == null) return;
    _snack('Looking for a new version…');
    final answered = await updater.check();
    if (!mounted) return;
    final release = updater.release;
    _snack(
      release != null
          ? '${AppInfo.name} ${release.version} is ready. Tap Update at the top.'
          : answered
          ? 'You have the newest version (${AppInfo.version}).'
          : "Couldn't check. Are you online?",
    );
  }

  Future<void> _openFolder() async {
    try {
      await Ytdl.showFolder('');
    } on YtdlException {
      _snack(
        'Your files are in ${AppInfo.saveFolderName}. Open your Files app and go there.',
      );
    }
  }

  Future<void> _shareApp() async {
    _snack('Preparing the app to share…');
    try {
      await Ytdl.shareApp();
      if (mounted) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    } on YtdlException catch (e) {
      _snack(e.message);
    }
  }

  SideMenu _menu() => SideMenu(
    groups: [
      [
        SideMenuItem(
          icon: Icons.auto_awesome_rounded,
          title: 'About the App',
          subtitle: 'What Namao can download',
          onTap: _fromMenu(_openAbout),
        ),
        if (widget.updater != null)
          SideMenuItem(
            icon: Icons.system_update_alt_rounded,
            title: 'Check for updates',
            subtitle: 'Version ${AppInfo.version}',
            onTap: _fromMenu(_checkForUpdate),
          ),
      ],
      [
        SideMenuItem(
          icon: Icons.music_video_rounded,
          title: 'Audio converter',
          subtitle: 'Turn a phone video into MP3',
          onTap: _fromMenu(_convert),
        ),
        SideMenuItem(
          icon: Icons.folder_open_rounded,
          title: 'Open the download folder',
          subtitle: AppInfo.saveFolderName,
          onTap: _fromMenu(_openFolder),
        ),
        SideMenuItem(
          icon: Icons.share_rounded,
          title: 'Share Namao',
          subtitle: 'Send the app to a friend',
          onTap: _fromMenu(_shareApp),
        ),
      ],
      const [SideMenuTheme()],
      [
        SideMenuItem(
          icon: Icons.forum_rounded,
          title: 'Report a bug or suggest an idea',
          onTap: _fromMenu(
            () => showSupportPopup(context, engineVersion: _c.version),
          ),
        ),
        SideMenuItem(
          icon: Icons.code_rounded,
          title: 'Namao on GitHub',
          subtitle: 'The open-source code',
          onTap: _fromMenu(() => _openUrl(AppInfo.sourceUrl)),
        ),
      ],
    ],
  );

  void _select(int i) {
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();
    // Files may have changed outside the app (deleted in the Files app, etc.).
    if (i == 1) _c.libraryChanged.value++;
    setState(() {
      _tab = i;
      _opened.add(i);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(
            statusBarColor: Colors.transparent,
            // The bar floats, so the strip under it is the page colour.
            systemNavigationBarColor: scheme.surface,
          ),
      // The phone's Back on another tab goes to the Download tab first; only Back on the
      // Download tab leaves the app. (Pages opened on top, like About, close as usual.)
      child: PopScope(
        canPop: _tab == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _tab != 0) _select(0);
        },
        child: Scaffold(
          key: _scaffold,
          // Pages scroll behind the floating bar.
          extendBody: true,
          // The side menu (☰ on the home page). Swiping it open only on the Download tab.
          drawer: _menu(),
          drawerEnableOpenDragGesture: _tab == 0,
          drawerScrimColor: Colors.black.withValues(alpha: 0.18),
          body: IndexedStack(
            index: _tab,
            children: [
              DownloadScreen(
                controller: _c,
                updater: widget.updater,
                onMenu: _openMenu,
                onAbout: _openAbout,
                onConvert: _convert,
              ),
              if (_opened.contains(1))
                FilesScreen(controller: _c)
              else
                const SizedBox.shrink(),
              if (_opened.contains(2))
                SettingsScreen(controller: _c, onOpenFiles: () => _select(1))
              else
                const SizedBox.shrink(),
            ],
          ),
          bottomNavigationBar: ListenableBuilder(
            listenable: _c,
            builder: (context, _) => FloatingNavBar(
              selected: _tab,
              onSelected: _select,
              items: [
                NavItem(
                  icon: Icons.download_outlined,
                  selectedIcon: Icons.download_rounded,
                  label: 'Download',
                  dot: _c.job != null,
                ),
                const NavItem(
                  icon: Icons.video_library_outlined,
                  selectedIcon: Icons.video_library_rounded,
                  label: 'Downloaded Files',
                ),
                // Red dot when the engine needs attention.
                NavItem(
                  icon: Icons.settings_outlined,
                  selectedIcon: Icons.settings_rounded,
                  label: 'Settings',
                  dot: _c.engine == EngineState.failed,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
