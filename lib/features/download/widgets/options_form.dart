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
                    const SizedBox(height: 24),
                    const SectionLabel('Quality'),
                    PillRow<int>(
                      values: DownloadOptions.qualities,
                      selected: options.maxHeight,
                      label: (q) => q == 0 ? 'Best' : '${q}p',
                      onSelected: (q) =>
                          _change(options.copyWith(maxHeight: q)),
                    ),
                    const SizedBox(height: 16),
                    InfoTile(
                      icon: Icons.subtitles_rounded,
                      title: 'English subtitles',
                      subtitle: 'Embedded in the video',
                      trailing: Switch(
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
/// the whole playlist, or some of its videos ("5-7", "2,5,9").
class PlaylistChoice extends StatefulWidget {
  const PlaylistChoice({
    super.key,
    required this.options,
    required this.linkKind,
    required this.onChanged,
  });

  final DownloadOptions options;
  final LinkKind linkKind;
  final ValueChanged<DownloadOptions> onChanged;

  @override
  State<PlaylistChoice> createState() => _PlaylistChoiceState();
}

enum _Scope { one, all, some }

class _PlaylistChoiceState extends State<PlaylistChoice> {
  late final _items = TextEditingController(
    text: widget.options.playlistItems ?? '',
  );

  DownloadOptions get _options => widget.options;

  /// A link to a playlist itself has no "this video" to fall back on.
  bool get _playlistOnly => widget.linkKind == LinkKind.playlistOnly;

  _Scope get _scope => switch (_options) {
    DownloadOptions(playlist: false) when !_playlistOnly => _Scope.one,
    DownloadOptions(playlistItems: null) => _Scope.all,
    _ => _Scope.some,
  };

  @override
  void dispose() {
    _items.dispose();
    super.dispose();
  }

  void _choose(_Scope scope) {
    HapticFeedback.selectionClick();
    widget.onChanged(switch (scope) {
      _Scope.one => _options.copyWith(playlist: false),
      _Scope.all => _options.withPlaylistItems(null),
      _Scope.some => _options.withPlaylistItems(_items.text),
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.linkKind != LinkKind.videoInPlaylist && !_playlistOnly) {
      return const SizedBox(width: double.infinity);
    }
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final typed = _options.playlistItems;
    final parsed = typed == null
        ? null
        : DownloadOptions.parsePlaylistItems(typed);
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _items,
                        // Digits, commas, dashes and spaces are all that can mean anything here.
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[0-9,\- ]'),
                          ),
                        ],
                        keyboardType: TextInputType.text,
                        autocorrect: false,
                        enableSuggestions: false,
                        maxLines: 1,
                        onChanged: (t) =>
                            widget.onChanged(_options.withPlaylistItems(t)),
                        decoration: InputDecoration(
                          labelText: 'Which videos?',
                          hintText: '5-7 or 2,5,9',
                          filled: true,
                          fillColor: scheme.surfaceContainerHigh,
                          prefixIcon: const Icon(
                            Icons.format_list_numbered_rounded,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                        child: Text(
                          parsed != null
                              ? 'Their numbers in the playlist. A dash means "from … to …".'
                              : (typed ?? '').trim().isEmpty
                              ? 'Type their numbers in the playlist: 5-7 means videos 5 to 7.'
                              : "That doesn't read as a list. Try 5-7 or 2,5,9.",
                          style: text.bodySmall?.copyWith(
                            color:
                                parsed == null &&
                                    (typed ?? '').trim().isNotEmpty
                                ? scheme.error
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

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
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? scheme.primary : Colors.transparent,
            width: 2,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: selected
                          ? scheme.primary
                          : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      icon,
                      color: selected
                          ? scheme.onPrimary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: text.titleMedium?.copyWith(color: fg),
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
