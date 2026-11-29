import 'package:flutter/material.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/download_job.dart';
import 'package:videodownloader/engine/download_problem.dart';

/// How the last download ended: saved, partly saved, cancelled or failed.
class OutcomeCard extends StatelessWidget {
  const OutcomeCard({super.key, required this.outcome, required this.onClose, this.onRetry});

  /// File names listed; the rest are counted ("…and 6 more").
  static const _shown = 2;

  final JobOutcome outcome;
  final VoidCallback onClose;

  /// Starts the same download again. The button shows only when nothing was saved.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final files = outcome.files;
    final error = outcome.error;
    // The failure in plain words, when it is one of the common ones.
    final problem = error != null && outcome.failed
        ? DownloadProblem.explain(error, url: outcome.url, retried: outcome.retried)
        : null;

    final (IconData icon, Color color, String title) = switch (outcome) {
      JobOutcome(ok: true) => (
        Icons.check_rounded,
        AppTheme.success,
        files.length == 1 ? 'Saved' : 'Saved ${files.length} files',
      ),
      JobOutcome(canceled: true) => (
        Icons.close_rounded,
        scheme.outline,
        files.isEmpty
            ? 'Cancelled'
            : 'Cancelled · kept ${files.length} finished',
      ),
      _ when files.isNotEmpty => (
        Icons.priority_high_rounded,
        AppTheme.warning,
        'Saved ${files.length} · some videos failed',
      ),
      _ => (Icons.priority_high_rounded, scheme.error, problem?.title ?? 'Download failed'),
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: Color.alphaBlend(color.withValues(alpha: 0.12), scheme.surface),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // One compact row: the mark, what happened, which file and where, and ×.
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: Icon(icon, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    for (final f in files.take(_shown))
                      Text(f, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall),
                    if (files.length > _shown)
                      Text(
                        '…and ${files.length - _shown} more',
                        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    if (files.isNotEmpty)
                      Text(
                        'in ${AppInfo.saveFolder}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                visualDensity: VisualDensity.compact,
                iconSize: 20,
                icon: const Icon(Icons.close_rounded),
                onPressed: onClose,
              ),
            ],
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 38, right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (problem != null) ...[
                    for (final tip in problem.tips)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(Icons.arrow_right_rounded, size: 18, color: scheme.onSurfaceVariant),
                            ),
                            const SizedBox(width: 4),
                            Expanded(child: Text(tip, style: text.bodyMedium)),
                          ],
                        ),
                      ),
                    const SizedBox(height: 2),
                    // The engine's own words, small, for whoever is asked to help.
                    Text(
                      'Details: $error',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ] else ...[
                    Text(error, style: TextStyle(color: scheme.error)),
                    const SizedBox(height: 4),
                    Text(
                      'If this keeps happening, open Settings → Update Engine.',
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                  if (outcome.failed && onRetry != null) ...[
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try again'),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
