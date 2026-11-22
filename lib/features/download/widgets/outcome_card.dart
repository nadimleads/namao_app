import 'package:flutter/material.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/download_job.dart';
import 'package:videodownloader/engine/download_problem.dart';

/// How the last download ended: saved, partly saved, cancelled or failed.
class OutcomeCard extends StatelessWidget {
  const OutcomeCard({super.key, required this.outcome, required this.onClose, this.onRetry});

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
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 16),
      decoration: BoxDecoration(
        color: Color.alphaBlend(color.withValues(alpha: 0.12), scheme.surface),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: Icon(icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: text.titleMedium)),
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close_rounded),
                onPressed: onClose,
              ),
            ],
          ),
          if (files.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8, right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.folder_rounded,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          AppInfo.saveFolder,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (final f in files.take(5))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        f,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium,
                      ),
                    ),
                  if (files.length > 5)
                    Text(
                      '…and ${files.length - 5} more',
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8, right: 8),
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
                    const SizedBox(height: 12),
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
