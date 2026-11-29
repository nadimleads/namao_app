import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/app_updater.dart';
import 'package:videodownloader/engine/ytdl.dart';

/// In the header, beside the About button, and only when a newer version of the app is out:
/// a small glowing "Update" button with the new version number under it. Tapping it
/// downloads the new version (the button shows how far) and opens Android's installer.
/// Takes no room when there is nothing to update.
class UpdateButton extends StatefulWidget {
  const UpdateButton({super.key, required this.updater, required this.busy});

  final AppUpdater updater;

  /// A download is running. Installing would end it, so the button asks to wait.
  final bool busy;

  @override
  State<UpdateButton> createState() => _UpdateButtonState();
}

class _UpdateButtonState extends State<UpdateButton> with SingleTickerProviderStateMixin {
  /// A few soft pulses when the button appears, then a steady glow. (A glow that never stops
  /// would keep redrawing the home page for as long as it is open.)
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 4800));

  static const _pulses = 3;

  bool _shown = false;

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _update() async {
    final updater = widget.updater;
    if (updater.downloading) return;
    if (widget.busy) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Finish or cancel the download first, then update.')));
      return;
    }
    HapticFeedback.mediumImpact();
    await updater.install();
    if (!mounted || updater.error == null) return;
    await _showError(updater.error!);
  }

  Future<void> _showError(String message) async {
    final page = widget.updater.release?.page ?? '';
    final again = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Couldn't update"),
        content: Text(message),
        actions: [
          // Mainly for "signed differently": the new version then has to be installed by hand.
          if (page.startsWith('https://'))
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
                Ytdl.openUrl(page).catchError((_) {});
              },
              child: const Text('Release page'),
            ),
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Close')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Try again')),
        ],
      ),
    );
    if (again == true && mounted) await _update();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.updater,
      builder: (context, _) {
        final updater = widget.updater;
        final release = updater.release;
        final showing = release != null;
        if (showing && !_shown) {
          _shown = true;
          if (!MediaQuery.disableAnimationsOf(context)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _pulse.forward(from: 0);
            });
          }
        }
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          switchInCurve: Curves.easeOutBack,
          transitionBuilder: (child, animation) => ScaleTransition(
            scale: animation,
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: showing
              ? Padding(
                  key: const ValueKey('update'),
                  padding: const EdgeInsets.only(left: 10),
                  child: _button(context, release.version),
                )
              : const SizedBox.shrink(key: ValueKey('none')),
        );
      },
    );
  }

  Widget _button(BuildContext context, String version) {
    final updater = widget.updater;
    final downloading = updater.downloading;
    final percent = updater.percent;
    final glow = AppTheme.accent.colors.first;
    final label = downloading
        ? (percent >= 0 ? 'Downloading the update, $percent%' : 'Downloading the update')
        : 'Update to version $version';

    return Semantics(
      container: true,
      button: true,
      label: label,
      onTap: downloading ? null : _update,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) {
          // 0 → 1 → 0, [_pulses] times over the animation, ending at rest.
          final t = _pulse.isAnimating ? 0.5 - 0.5 * math.cos(2 * math.pi * _pulses * _pulse.value) : 0.0;
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: glow.withValues(alpha: 0.45 + 0.3 * t),
                  blurRadius: 14 + 10 * t,
                  spreadRadius: 1.5 * t,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: child,
          );
        },
        child: Material(
          type: MaterialType.transparency,
          child: Ink(
            decoration: BoxDecoration(gradient: AppTheme.accent, borderRadius: BorderRadius.circular(16)),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: downloading ? null : _update,
              child: SizedBox(
                height: 46,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  // Large text shrinks to fit instead of overflowing the header.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (downloading)
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              value: percent >= 0 ? percent / 100 : null,
                              strokeWidth: 2.4,
                              color: Colors.white,
                              backgroundColor: Colors.white24,
                            ),
                          )
                        else
                          const Icon(Icons.system_update_alt_rounded, color: Colors.white, size: 20),
                        const SizedBox(width: 8),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              downloading ? 'Updating' : 'Update',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                height: 1.1,
                              ),
                            ),
                            Text(
                              downloading ? (percent >= 0 ? '$percent%' : '…') : 'v$version',
                              style: const TextStyle(
                                color: Color(0xE6FFFFFF),
                                fontWeight: FontWeight.w600,
                                fontSize: 11.5,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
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
