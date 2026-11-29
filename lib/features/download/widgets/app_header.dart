import 'package:flutter/material.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/app_updater.dart';
import 'package:videodownloader/features/download/widgets/update_button.dart';
import 'package:videodownloader/widgets/app_logo.dart';

/// The logo and the app's name at the top of the main page, with a small button on the
/// right that opens "About the App" (what it can download, and from where). When a newer
/// version of the app is out, a glowing "Update" button appears just before it.
class AppHeader extends StatelessWidget {
  const AppHeader({super.key, this.onAbout, this.updater, this.busy = false});

  /// Opens the About page. Without it, the button isn't shown.
  final VoidCallback? onAbout;

  /// New versions of the app itself. Without it, there is no Update button.
  final AppUpdater? updater;

  /// A download is running (the Update button then asks to wait).
  final bool busy;

  /// Room the name keeps on a narrow phone; the Update button shrinks before the name does.
  static const _minName = 64.0;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        // logo 48 + gap 14, and the About button 46 + gap 10 when there is one.
        final fixed = 48 + 14 + (onAbout != null ? 56 : 0);
        final forUpdate = (constraints.maxWidth - fixed - _minName).clamp(0.0, double.infinity);
        return Row(
          children: [
            const AppLogo(size: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                AppInfo.name,
                style: text.titleLarge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (updater != null)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: forUpdate),
                child: UpdateButton(updater: updater!, busy: busy),
              ),
            if (onAbout != null) ...[
              const SizedBox(width: 10),
              _AboutButton(onPressed: onAbout!),
            ],
          ],
        );
      },
    );
  }
}

/// The way into "About the App": a soft rounded tile with a sparkle in the app's own
/// red-to-orange, so it belongs with the logo beside it instead of looking like a stray icon.
class _AboutButton extends StatelessWidget {
  const _AboutButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // The label is given here, not left to the tooltip: a tooltip alone doesn't reach
    // screen readers on Android (found on the emulator).
    return Semantics(
      // Its own item for screen readers; otherwise it is read together with the app's name.
      container: true,
      button: true,
      label: 'About the App',
      onTap: onPressed,
      excludeSemantics: true,
      child: Tooltip(
        message: 'About the App',
        excludeFromSemantics: true,
        child: Material(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(
              width: 46,
              height: 46,
              child: Center(
                // Paints the icon with the accent gradient.
                child: ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (bounds) =>
                      AppTheme.accent.createShader(bounds),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    size: 24,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
