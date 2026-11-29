import 'package:flutter/material.dart';
import 'package:videodownloader/engine/download_job.dart';

/// What a running download shows: the ring, the title, size / speed / time left, and Cancel.
class ProgressCard extends StatelessWidget {
  const ProgressCard({super.key, required this.job, required this.onCancel});

  final DownloadJob job;
  final VoidCallback onCancel;

  static String _eta(int s) => s >= 3600
      ? '${s ~/ 3600}h ${(s % 3600) ~/ 60}m'
      : '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    // The job announces every progress update, and only this card listens.
    return ListenableBuilder(
      listenable: job,
      builder: (context, _) => _card(context),
    );
  }

  Widget _card(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final downloading =
        job.phase == 'Downloading' && job.percent >= 0 && !job.cancelling;
    // Converting a video from the phone has a percentage too, but no size or speed.
    final ringPercent = job.showsPercent ? job.percent : null;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          _Ring(percent: ringPercent),
          const SizedBox(height: 12),
          if (job.itemCount != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Video ${job.item} of ${job.itemCount}',
                style: text.labelMedium?.copyWith(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            job.title.isEmpty ? job.url : job.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            job.options.summary,
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: downloading
                ? Row(
                    key: const ValueKey('stats'),
                    children: [
                      Expanded(
                        child: _Stat(label: 'Size', value: job.size ?? '–'),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _Stat(label: 'Speed', value: job.speed ?? '–'),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _Stat(
                          label: 'Time left',
                          value: job.eta > 0 ? _eta(job.eta) : '–',
                        ),
                      ),
                    ],
                  )
                : Container(
                    key: const ValueKey('phase'),
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      job.phase,
                      textAlign: TextAlign.center,
                      style: text.titleSmall,
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: OutlinedButton.icon(
              onPressed: job.cancelling ? null : onCancel,
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.close_rounded, size: 18),
              label: Text(job.cancelling ? 'Cancelling…' : 'Cancel'),
            ),
          ),
        ],
      ),
    );
  }
}

/// The progress ring; spins while there's no percentage (getting info, merging…).
class _Ring extends StatelessWidget {
  const _Ring({required this.percent});

  final double? percent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final p = percent;
    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(
        fit: StackFit.expand,
        alignment: Alignment.center,
        children: [
          if (p == null)
            CircularProgressIndicator(
              strokeWidth: 7,
              strokeCap: StrokeCap.round,
              backgroundColor: scheme.surfaceContainerHighest,
            )
          else
            TweenAnimationBuilder<double>(
              tween: Tween(end: p / 100),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOut,
              builder: (context, value, _) => CircularProgressIndicator(
                value: value,
                strokeWidth: 7,
                strokeCap: StrokeCap.round,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
          Center(
            child: p == null
                ? Icon(Icons.download_rounded, size: 30, color: scheme.primary)
                : Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: p.toStringAsFixed(p >= 100 ? 0 : 1),
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1,
                          ),
                        ),
                        TextSpan(
                          text: '%',
                          style: text.labelLarge?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 1,
            style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
