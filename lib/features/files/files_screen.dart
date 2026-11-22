import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/download_controller.dart';
import 'package:videodownloader/engine/ytdl.dart';
import 'package:videodownloader/features/files/file_labels.dart';

/// Everything saved in Download/Video Downloader/, newest first: tap to play, ⋮ to share or delete.
class FilesScreen extends StatefulWidget {
  const FilesScreen({super.key, required this.controller, this.onConvert});

  final DownloadController controller;

  /// "Convert a video to audio" was tapped. The app shell runs it (and shows the progress
  /// on the Download tab). Without it, the button isn't shown.
  final VoidCallback? onConvert;

  @override
  State<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends State<FilesScreen> {
  List<LibraryItem>? _items;
  String? _error;

  /// Thumbnails are loaded once per file and kept while the app runs.
  static final _previews = <String, Future<LibraryPreview>>{};

  @override
  void initState() {
    super.initState();
    widget.controller.libraryChanged.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.controller.libraryChanged.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final items = await Ytdl.library();
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
        });
      }
    } on YtdlException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _open(LibraryItem f) async {
    try {
      await Ytdl.openFile(f);
    } on YtdlException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _share(LibraryItem f) async {
    try {
      await Ytdl.shareFile(f);
    } on YtdlException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _delete(LibraryItem f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this file?'),
        content: Text(f.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      if (await Ytdl.deleteFile(f)) {
        HapticFeedback.mediumImpact();
        _previews.remove(f.uri);
        setState(() => _items?.remove(f));
        _snack('Deleted');
      }
    } on YtdlException catch (e) {
      _snack(e.message);
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = _items;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Downloaded Files'),
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      body: Column(
        children: [
          if (widget.onConvert != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: ConvertButton(onPressed: widget.onConvert!),
            ),
          Expanded(child: _list(context, items)),
        ],
      ),
    );
  }

  Widget _list(BuildContext context, List<LibraryItem>? items) {
    return RefreshIndicator(
      onRefresh: _load,
      child: switch (items) {
        null when _error != null => _Message(
          icon: Icons.error_outline_rounded,
          title: "Couldn't read your files",
          subtitle: _error!,
        ),
        null => const Center(child: CircularProgressIndicator()),
        [] => const _Message(
          icon: Icons.video_library_outlined,
          title: 'Nothing here yet',
          subtitle: 'Videos and audio you download will show up here.',
        ),
        final list => ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          // Clears the floating bar.
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final f = list[i];
            return _FileTile(
              item: f,
              preview: _previews.putIfAbsent(f.uri, () => Ytdl.preview(f.uri)),
              onOpen: () => _open(f),
              onShare: () => _share(f),
              onDelete: () => _delete(f),
            );
          },
        ),
      },
    );
  }
}

class _FileTile extends StatelessWidget {
  const _FileTile({
    required this.item,
    required this.preview,
    required this.onOpen,
    required this.onShare,
    required this.onDelete,
  });

  final LibraryItem item;
  final Future<LibraryPreview> preview;
  final VoidCallback onOpen;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final details = [
      if (item.folder.isNotEmpty) item.folder,
      formatSize(item.size),
      formatDate(item.date, DateTime.now()),
    ].join('  ·  ');
    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              _Thumb(item: item, preview: preview),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _title(item.name),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      details,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'More',
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: scheme.onSurfaceVariant,
                ),
                onSelected: (v) => v == 'share' ? onShare() : onDelete(),
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'share',
                    child: ListTile(
                      leading: Icon(Icons.share_rounded),
                      title: Text('Share'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      leading: Icon(Icons.delete_outline_rounded),
                      title: Text('Delete'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "001 - My Video.mp4" -> "My Video"
  static String _title(String name) {
    final dot = name.lastIndexOf('.');
    return (dot > 0 ? name.substring(0, dot) : name).replaceFirst(
      RegExp(r'^\d{3} - '),
      '',
    );
  }
}

/// The thumbnail with the length in the corner; an icon until (or if no) picture loads.
class _Thumb extends StatelessWidget {
  const _Thumb({required this.item, required this.preview});

  final LibraryItem item;
  final Future<LibraryPreview> preview;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = item.isAudio ? const Size(64, 64) : const Size(104, 64);
    return SizedBox.fromSize(
      size: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: FutureBuilder<LibraryPreview>(
          future: preview,
          builder: (context, snap) {
            final p = snap.data;
            final image = p?.image;
            return Stack(
              fit: StackFit.expand,
              children: [
                if (image != null)
                  Image.memory(image, fit: BoxFit.cover, gaplessPlayback: true)
                else
                  DecoratedBox(
                    decoration: const BoxDecoration(gradient: AppTheme.accent),
                    child: Icon(
                      item.isAudio
                          ? Icons.music_note_rounded
                          : Icons.movie_rounded,
                      color: Colors.white,
                    ),
                  ),
                if (p != null && p.duration > Duration.zero)
                  Positioned(
                    right: 4,
                    bottom: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        formatDuration(p.duration),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                if (image == null &&
                    snap.connectionState != ConnectionState.done)
                  ColoredBox(color: scheme.surface.withValues(alpha: 0.2)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    // Scrollable, so pull-to-refresh works on an empty list too.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        32,
        120,
        32,
        32 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Icon(icon, size: 56, color: scheme.onSurfaceVariant),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: text.titleMedium),
        const SizedBox(height: 6),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// "Convert a video to audio": pick a video that is already on the phone and get its
/// sound as an MP3, saved with the downloads.
class ConvertButton extends StatelessWidget {
  const ConvertButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.music_video_rounded,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Convert a video to audio',
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Pick a video on your phone and get an MP3',
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
