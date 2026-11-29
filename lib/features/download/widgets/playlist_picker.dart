import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/ytdl.dart';

/// What was ticked in the "Pick videos" popup (places in the playlist, from 1), and how
/// many videos the playlist has.
typedef PlaylistPick = ({Set<int> positions, int total});

/// Opens the "Pick videos" popup: the playlist's videos by name, each with a checkbox,
/// and "Select all" at the top. [load] reads the list; [picked] are ticked to begin with.
/// Returns what was ticked when Done is tapped, or null when the popup was closed.
Future<PlaylistPick?> showPlaylistPicker(
  BuildContext context, {
  required Future<PlaylistInfo> Function() load,
  Set<int> picked = const {},
}) => showDialog<PlaylistPick>(
  context: context,
  builder: (_) => PlaylistPicker(load: load, picked: picked),
);

class PlaylistPicker extends StatefulWidget {
  const PlaylistPicker({super.key, required this.load, this.picked = const {}});

  final Future<PlaylistInfo> Function() load;
  final Set<int> picked;

  @override
  State<PlaylistPicker> createState() => _PlaylistPickerState();
}

class _PlaylistPickerState extends State<PlaylistPicker> {
  late Future<PlaylistInfo> _list = widget.load();
  late final Set<int> _picked = {...widget.picked};

  void _retry() {
    // A block, not an arrow: setState must not be handed back the Future.
    setState(() {
      _list = widget.load();
    });
  }

  void _toggle(int position) {
    HapticFeedback.selectionClick();
    setState(() {
      if (!_picked.remove(position)) _picked.add(position);
    });
  }

  /// Everything ticked: untick all. Otherwise: tick all.
  void _toggleAll(PlaylistInfo info) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_picked.length == info.entries.length) {
        _picked.clear();
      } else {
        _picked.addAll([for (final e in info.entries) e.position]);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Dialog(
      backgroundColor: scheme.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: FutureBuilder<PlaylistInfo>(
        future: _list,
        builder: (context, snap) {
          final info = snap.connectionState == ConnectionState.done ? snap.data : null;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                subtitle: info == null || info.title.isEmpty ? 'Tick the ones you want' : info.title,
                onClose: () => Navigator.of(context).pop(),
              ),
              if (snap.connectionState != ConnectionState.done)
                const _Loading()
              else if (info == null)
                _Failed(error: '${snap.error}', onRetry: _retry)
              else if (info.entries.isEmpty)
                const _Message("This playlist has no videos the app can see.")
              else
                ..._videos(context, info),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _videos(BuildContext context, PlaylistInfo info) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final total = info.entries.length;
    final count = _picked.length;
    final checkboxShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(6));
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: Material(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: CheckboxListTile(
            // Ticked when all are, empty when none are, a dash in between.
            tristate: true,
            value: count == 0 ? false : (count == total ? true : null),
            onChanged: (_) => _toggleAll(info),
            controlAffinity: ListTileControlAffinity.leading,
            checkboxShape: checkboxShape,
            contentPadding: const EdgeInsets.only(left: 8, right: 16),
            title: Text('Select all', style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            secondary: Text(
              '$count of $total',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ),
      Flexible(
        child: ListView.builder(
          // A short list makes a short popup; a long one fills the screen and scrolls.
          shrinkWrap: total <= 30,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          itemCount: total,
          itemBuilder: (context, i) {
            final e = info.entries[i];
            return CheckboxListTile(
              value: _picked.contains(e.position),
              onChanged: (_) => _toggle(e.position),
              controlAffinity: ListTileControlAffinity.leading,
              checkboxShape: checkboxShape,
              contentPadding: const EdgeInsets.only(left: 8, right: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: Text(
                e.title.isEmpty ? 'No title' : e.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                [
                  'Video ${e.position}',
                  if (e.duration != null) _length(e.duration!),
                ].join(' · '),
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            );
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: FilledButton(
          onPressed: count == 0
              ? null
              : () => Navigator.of(context).pop<PlaylistPick>((positions: {..._picked}, total: total)),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(
            count == 0 ? 'Tick the videos you want' : 'Done · ${count == 1 ? '1 video' : '$count videos'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    ];
  }

  /// "3:15", or "1:02:05" for an hour or more.
  static String _length(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final s = two(d.inSeconds % 60);
    return d.inHours > 0 ? '${d.inHours}:${two(d.inMinutes % 60)}:$s' : '${d.inMinutes}:$s';
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.subtitle, required this.onClose});

  final String subtitle;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 8, 8),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: AppTheme.accent,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(Icons.checklist_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Pick videos', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Close',
            onPressed: onClose,
            icon: Icon(Icons.close_rounded, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
      child: Column(
        children: [
          const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3)),
          const SizedBox(height: 16),
          Text('Reading the playlist…', style: text.titleSmall, textAlign: TextAlign.center),
          const SizedBox(height: 2),
          Text(
            'A long one can take a few seconds',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.error, required this.onRetry});

  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.cloud_off_rounded, size: 36, color: scheme.onSurfaceVariant),
          const SizedBox(height: 10),
          Text(
            "Couldn't load the videos",
            textAlign: TextAlign.center,
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Check your internet and try again. Or close this and choose All videos.',
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Text(
            'Details: $error',
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant.withValues(alpha: 0.8)),
          ),
          const SizedBox(height: 14),
          FilledButton.tonalIcon(
            onPressed: onRetry,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}
