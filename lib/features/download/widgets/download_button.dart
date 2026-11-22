import 'package:flutter/material.dart';
import 'package:videodownloader/app/app_theme.dart';

/// The big gradient button; grey while there's nothing to download or the engine isn't ready.
class DownloadButton extends StatelessWidget {
  const DownloadButton({
    super.key,
    required this.onPressed,
    this.waiting = false,
  });

  final VoidCallback? onPressed;

  /// The engine is still getting ready, so say that instead of looking broken.
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final on = onPressed != null;
    final fg = on ? Colors.white : scheme.onSurface.withValues(alpha: 0.38);
    return Semantics(
      button: true,
      enabled: on,
      label: 'Download',
      onTap: onPressed,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        height: 62,
        decoration: BoxDecoration(
          gradient: on ? AppTheme.accent : null,
          color: on ? null : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(22),
          boxShadow: on
              ? [
                  BoxShadow(
                    color: AppTheme.accent.colors.first.withValues(alpha: 0.40),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onPressed,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (waiting)
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: fg,
                    ),
                  )
                else
                  Icon(Icons.download_rounded, color: fg),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    waiting ? 'Getting ready…' : 'Download',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
