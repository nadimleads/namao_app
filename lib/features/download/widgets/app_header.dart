import 'package:flutter/material.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/app_updater.dart';
import 'package:videodownloader/features/download/widgets/pulsing_glow.dart';
import 'package:videodownloader/features/download/widgets/update_button.dart';
import 'package:videodownloader/widgets/app_logo.dart';

/// The top of the main page: the glowing logo and the app's name (tapping them opens the side
/// menu), and on the right a small button that opens "About the App". When a newer version of
/// the app is out, a glowing "Update" button appears just before it.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    this.onMenu,
    this.onAbout,
    this.updater,
    this.busy = false,
  });

  /// Opens the side menu (tapping the logo or the name). Without it, they aren't tappable.
  final VoidCallback? onMenu;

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
        final forUpdate = (constraints.maxWidth - fixed - _minName).clamp(
          0.0,
          double.infinity,
        );
        return Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: _Brand(onTap: onMenu, nameStyle: text.titleLarge),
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

/// The logo and the name. With [onTap] they open the side menu, and the logo glows (a few
/// pulses when the page opens, then steady) so it reads as something to tap.
class _Brand extends StatelessWidget {
  const _Brand({required this.onTap, required this.nameStyle});

  final VoidCallback? onTap;
  final TextStyle? nameStyle;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onTap != null)
          PulsingGlow(
            borderRadius: BorderRadius.circular(16),
            strength: 0.8,
            child: const AppLogo(size: 48),
          )
        else
          const AppLogo(size: 48),
        const SizedBox(width: 14),
        Flexible(
          child: Text(
            AppInfo.name,
            style: nameStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
    final tap = onTap;
    if (tap == null) return row;
    return Semantics(
      container: true,
      button: true,
      label: '${AppInfo.name}, open the menu',
      onTap: tap,
      excludeSemantics: true,
      child: Tooltip(
        message: 'Open the menu',
        excludeFromSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: tap,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: row,
            ),
          ),
        ),
      ),
    );
  }
}

/// The way into "About the App": a soft rounded tile with a sparkle in the app's own
/// red-to-orange, so it belongs with the logo beside it instead of looking like a stray icon.
class _AboutButton extends StatelessWidget {
  const _AboutButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => _TileButton(
    label: 'About the App',
    onPressed: onPressed,
    // Paints the icon with the accent gradient.
    child: ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => AppTheme.accent.createShader(bounds),
      child: const Icon(
        Icons.auto_awesome_rounded,
        size: 24,
        color: Colors.white,
      ),
    ),
  );
}

/// A 46 px soft rounded tile button of the header (☰ and About).
class _TileButton extends StatelessWidget {
  const _TileButton({
    required this.label,
    required this.onPressed,
    required this.child,
  });

  final String label;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // The label is given here, not left to the tooltip: a tooltip alone doesn't reach
    // screen readers on Android (found on the emulator).
    return Semantics(
      // Its own item for screen readers; otherwise it is read together with the app's name.
      container: true,
      button: true,
      label: label,
      onTap: onPressed,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Material(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(width: 46, height: 46, child: Center(child: child)),
          ),
        ),
      ),
    );
  }
}
