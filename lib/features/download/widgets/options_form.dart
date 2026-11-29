import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:videodownloader/engine/download_options.dart';
import 'package:videodownloader/widgets/info_tile.dart';
import 'package:videodownloader/widgets/pill_row.dart';
import 'package:videodownloader/widgets/section_label.dart';

/// Format, quality and subtitles: chosen right before downloading.
class OptionsForm extends StatelessWidget {
  const OptionsForm({
    super.key,
    required this.options,
    required this.onChanged,
  });

  final DownloadOptions options;
  final ValueChanged<DownloadOptions> onChanged;

  void _change(DownloadOptions o) {
    HapticFeedback.selectionClick();
    onChanged(o);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('Format'),
        Row(
          children: [
            Expanded(
              child: _FormatCard(
                icon: Icons.movie_rounded,
                title: 'Video',
                subtitle: 'MP4',
                selected: !options.audioOnly,
                onTap: () => _change(options.copyWith(audioOnly: false)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _FormatCard(
                icon: Icons.music_note_rounded,
                title: 'Audio',
                subtitle: 'MP3',
                selected: options.audioOnly,
                onTap: () => _change(options.copyWith(audioOnly: true)),
              ),
            ),
          ],
        ),
        // Quality and subtitles only make sense for video.
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: options.audioOnly
              ? const SizedBox(width: double.infinity)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 16),
                    const SectionLabel('Quality'),
                    PillRow<int>(
                      values: DownloadOptions.qualities,
                      selected: options.maxHeight,
                      label: (q) => q == 0 ? 'Best' : '${q}p',
                      onSelected: (q) =>
                          _change(options.copyWith(maxHeight: q)),
                    ),
                    const SizedBox(height: 10),
                    InfoTile(
                      icon: Icons.subtitles_rounded,
                      title: 'English subtitles',
                      subtitle: 'Embedded in the video',
                      trailing: Switch(
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        value: options.subtitles,
                        onChanged: (v) =>
                            _change(options.copyWith(subtitles: v)),
                      ),
                      onTap: () => _change(
                        options.copyWith(subtitles: !options.subtitles),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// Asked on the main page, and only when the link belongs to a playlist: this video,
/// the whole playlist, or some of its videos, ticked by name in a popup ([onPick]).
class PlaylistChoice extends StatelessWidget {
  const PlaylistChoice({
    super.key,
    required this.options,
    required this.linkKind,
    required this.onChanged,
    required this.onPick,
  });

  final DownloadOptions options;
  final LinkKind linkKind;
  final ValueChanged<DownloadOptions> onChanged;

  /// "Pick videos" was tapped, or the row of picked videos (to change them): open the popup.
  final VoidCallback onPick;

  /// A link to a playlist itself has no "this video" to fall back on.
  bool get _playlistOnly => linkKind == LinkKind.playlistOnly;

  _Scope get _scope => switch (options) {
    DownloadOptions(playlist: false) when !_playlistOnly => _Scope.one,
    DownloadOptions(playlistItems: null) => _Scope.all,
    _ => _Scope.some,
  };

  void _choose(_Scope scope) {
    HapticFeedback.selectionClick();
    switch (scope) {
      case _Scope.one:
        onChanged(options.copyWith(playlist: false));
      case _Scope.all:
        onChanged(options.withPlaylistItems(null));
      case _Scope.some:
        // Only becomes the choice once videos are ticked in the popup.
        onPick();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (linkKind != LinkKind.videoInPlaylist && !_playlistOnly) {
      return const SizedBox(width: double.infinity);
    }
    final scheme = Theme.of(context).colorScheme;
    final picked = options.playlistPositions.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(
          _playlistOnly
              ? 'This link is a playlist'
              : 'This link is part of a playlist',
        ),
        PillRow<_Scope>(
          values: [if (!_playlistOnly) _Scope.one, _Scope.all, _Scope.some],
          selected: _scope,
          label: (s) => switch (s) {
            _Scope.one => 'This video',
            _Scope.all => 'All videos',
            _Scope.some => 'Pick videos',
          },
          onSelected: _choose,
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _scope != _Scope.some
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: InfoTile(
                    icon: Icons.checklist_rounded,
                    title: picked == 1 ? '1 video picked' : '$picked videos picked',
                    subtitle: 'Tap to change which ones',
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: scheme.onSurfaceVariant,
                    ),
                    onTap: onPick,
                  ),
                ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

enum _Scope { one, all, some }

class _FormatCard extends StatelessWidget {
  const _FormatCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final fg = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: '$title ($subtitle)',
      onTap: onTap,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer
              : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? scheme.primary : Colors.transparent,
            width: 2,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: selected
                          ? scheme.primary
                          : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      icon,
                      size: 19,
                      color: selected
                          ? scheme.onPrimary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: text.titleSmall?.copyWith(color: fg, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          subtitle,
                          style: text.bodySmall?.copyWith(
                            color: fg.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
