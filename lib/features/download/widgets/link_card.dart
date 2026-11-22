import 'package:flutter/material.dart';
import 'package:videodownloader/engine/download_options.dart';
import 'package:videodownloader/features/download/widgets/site_brand.dart';

/// The coloured card with the link box, the Paste button and the chips under it.
class LinkCard extends StatelessWidget {
  const LinkCard({
    super.key,
    required this.controller,
    required this.enabled,
    required this.linkKind,
    required this.onPaste,
  });

  final TextEditingController controller;
  final bool enabled;
  final LinkKind linkKind;
  final VoidCallback onPaste;

  /// "youtube.com" from the link, or null while it isn't a link yet.
  String? get _site {
    final uri = Uri.tryParse(controller.text.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
    return uri.host.replaceFirst(RegExp(r'^(www|m)\.'), '');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final empty = controller.text.isEmpty;
    final site = _site;
    final brand = site == null ? SiteBrand.none : SiteBrand.of(controller.text);
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: brand.outline),
    );
    // The colours blend into the site's own when a link is pasted, and back when cleared.
    return AnimatedContainer(
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: brand.gradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: brand.glow.withValues(alpha: 0.30),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      // Drawn on top, so the outline never moves what's inside the card.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: brand.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Need to Download? Namao!',
            style: text.titleMedium?.copyWith(
              color: Colors.white,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Paste a link, or use Share and pick this app from any platform.',
            style: text.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: controller,
            enabled: enabled,
            keyboardType: TextInputType.url,
            autocorrect: false,
            maxLines: 1,
            style: TextStyle(color: scheme.onSurface),
            cursorColor: scheme.primary,
            decoration: InputDecoration(
              hintText: 'Put your link here',
              hintStyle: TextStyle(
                color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
              ),
              filled: true,
              fillColor: scheme.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
              border: fieldBorder,
              enabledBorder: fieldBorder,
              focusedBorder: fieldBorder,
              disabledBorder: fieldBorder,
              prefixIcon: Icon(
                Icons.link_rounded,
                color: scheme.onSurfaceVariant,
              ),
              suffixIcon: !enabled || empty
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      icon: Icon(
                        Icons.close_rounded,
                        color: scheme.onSurfaceVariant,
                      ),
                      onPressed: controller.clear,
                    ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: empty && enabled
                  ? _GlassButton(
                      icon: Icons.content_paste_rounded,
                      label: 'Paste',
                      onPressed: onPaste,
                    )
                  : Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (site != null)
                          _GlassChip(
                            icon: Icons.check_circle_rounded,
                            label: site,
                          ),
                        if (linkKind == LinkKind.videoInPlaylist ||
                            linkKind == LinkKind.playlistOnly)
                          const _GlassChip(
                            icon: Icons.playlist_play_rounded,
                            label: 'Playlist',
                          ),
                        if (site == null && !empty)
                          const _GlassChip(
                            icon: Icons.help_outline_rounded,
                            label: 'Not a link yet',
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

class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.22),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
