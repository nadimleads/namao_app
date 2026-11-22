import 'package:flutter/material.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/engine/ytdl.dart';

/// "Developed by Nadim N Zubary" at the bottom of the main page; the name opens GitHub.
class DeveloperCredit extends StatelessWidget {
  const DeveloperCredit({super.key});

  static const url = AppInfo.developerUrl;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Developed by',
          style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
        TextButton.icon(
          onPressed: () => Ytdl.openUrl(url).catchError((_) {}),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            visualDensity: VisualDensity.compact,
            textStyle: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          icon: const Icon(Icons.open_in_new_rounded, size: 16),
          label: const Text(AppInfo.developer),
        ),
      ],
    );
  }
}
