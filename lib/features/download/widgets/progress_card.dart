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
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        children: [
          _Ring(percent: ringPercent),
          const SizedBox(height: 20),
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
            const SizedBox(height: 10),
          ],
          Text(
            job.title.isEmpty ? job.url : job.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: text.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            job.options.summary,
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 18),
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
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      job.phase,
                      textAlign: TextAlign.center,
                      style: text.titleSmall,
                    ),
                  ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              onPressed: job.cancelling ? null : onCancel,
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              icon: const Icon(Icons.close_rounded),
              label: Text(job.cancelling ? 'Cancelling…' : 'Cancel'),
            ),
          ),
        ],
      ),
    );
  }
}

/// The big progress ring; spins while there's no percentage (getting info, merging…).
class _Ring extends StatelessWidget {
  const _Ring({required this.percent});

  final double? percent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final p = percent;
    return SizedBox(
      width: 132,
      height: 132,
      child: Stack(
        fit: StackFit.expand,
        alignment: Alignment.center,
        children: [
          if (p == null)
            CircularProgressIndicator(
              strokeWidth: 10,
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
                strokeWidth: 10,
                strokeCap: StrokeCap.round,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
          Center(
            child: p == null
                ? Icon(Icons.download_rounded, size: 40, color: scheme.primary)
                : Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: p.toStringAsFixed(p >= 100 ? 0 : 1),
                          style: text.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1,
                          ),
                        ),
                        TextSpan(
                          text: '%',
                          style: text.titleMedium?.copyWith(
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
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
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
          const SizedBox(height: 2),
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
