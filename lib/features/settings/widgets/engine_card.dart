import 'package:flutter/material.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/download_controller.dart';

/// The yt-dlp engine's state and its update button.
class EngineCard extends StatelessWidget {
  const EngineCard({
    super.key,
    required this.controller,
    required this.onUpdate,
  });

  final DownloadController controller;
  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final (Color color, String label) = switch (controller.engine) {
      EngineState.ready => (AppTheme.success, 'Ready'),
      EngineState.starting => (AppTheme.warning, 'Starting…'),
      EngineState.updating => (AppTheme.warning, 'Updating…'),
      EngineState.failed => (scheme.error, 'Not working'),
    };
    final working =
        controller.engine == EngineState.starting ||
        controller.engine == EngineState.updating;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Text(
                label,
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            controller.engineMessage,
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(
            'If downloads start failing, update the Engine. It also updates itself each time the app opens. No Worries!',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          // Quiet on purpose: it's rarely needed, since the engine updates itself.
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: controller.canUpdate ? onUpdate : null,
              style: OutlinedButton.styleFrom(
                foregroundColor: scheme.onSurfaceVariant,
                side: BorderSide(color: scheme.outlineVariant),
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: working
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: scheme.onSurfaceVariant,
                      ),
                    )
                  : const Icon(Icons.system_update_alt_rounded, size: 16),
              label: const Text('Update Engine'),
            ),
          ),
        ],
      ),
    );
  }
}
