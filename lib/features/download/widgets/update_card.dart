import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/app_updater.dart';
import 'package:videodownloader/engine/ytdl.dart';

/// Near the top of the home page, and only when a newer version of the app is out:
/// "Update now" downloads it and opens Android's installer. Takes no room otherwise.
class UpdateCard extends StatelessWidget {
  const UpdateCard({
    super.key,
    required this.updater,
    required this.busy,
    this.padding = EdgeInsets.zero,
  });

  final AppUpdater updater;

  /// A download is running. Installing would end it, so the button waits.
  final bool busy;

  /// Around the card when it shows.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: updater,
      builder: (context, _) => AnimatedSize(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: updater.showing
            ? Padding(padding: padding, child: _card(context, updater.release!))
            : const SizedBox(width: double.infinity),
      ),
    );
  }

  Widget _card(BuildContext context, AppRelease release) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final error = updater.error;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: AppTheme.accent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.system_update_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Update available', style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    Text(
                      '${AppInfo.name} ${release.version} is ready',
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (!updater.downloading)
                IconButton(
                  tooltip: 'Later',
                  onPressed: updater.dismiss,
                  icon: Icon(Icons.close_rounded, color: scheme.onSurfaceVariant),
                )
              else
                const SizedBox(width: 8),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: updater.downloading
                ? _progress(context)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (error != null) ...[
                        Text(error, style: text.bodySmall?.copyWith(color: scheme.error)),
                        const SizedBox(height: 10),
                      ],
                      FilledButton.icon(
                        onPressed: busy
                            ? null
                            : () {
                                HapticFeedback.mediumImpact();
                                updater.install();
                              },
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.download_rounded, size: 20),
                        label: Text(error == null ? 'Update now' : 'Try again'),
                      ),
                      if (busy)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'You can update when this download finishes',
                            textAlign: TextAlign.center,
                            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      // Mainly for "signed differently": the new version has to be installed by hand.
                      if (error != null && release.page.startsWith('https://'))
                        TextButton(
                          onPressed: () => Ytdl.openUrl(release.page).catchError((_) {}),
                          child: const Text('Open the release page'),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _progress(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final percent = updater.percent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: percent >= 0 ? percent / 100 : null,
            minHeight: 6,
            backgroundColor: scheme.surfaceContainerHighest,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          percent >= 0 ? 'Downloading the update… $percent%' : 'Downloading the update…',
          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
