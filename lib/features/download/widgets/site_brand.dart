import 'package:flutter/material.dart';

/// Sites that get their own colours on the link card. Everything else keeps the app's accent.
enum SiteBrand {
  none([Color(0xFFFF2D55), Color(0xFFFF5446), Color(0xFFFF7A3D)]),
  youtube([Color(0xFFFF4545), Color(0xFFE5121A), Color(0xFFB00012)]),
  facebook([Color(0xFF0B57C9), Color(0xFF1877F2), Color(0xFF6FA8FF)]),
  instagram([Color(0xFF833AB4), Color(0xFFE1306C), Color(0xFFF77737)]),
  // Black would vanish into the dark theme's page, so it gets a red glow and a faint outline.
  tiktok(
    [Color(0xFF0B0B0F), Color(0xFF26131A), Color(0xFFFE2C55)],
    glow: Color(0xFFFE2C55),
    outline: Color(0x29FFFFFF),
  );

  // Always three colours, so one gradient blends smoothly into the next.
  const SiteBrand(
    this.colors, {
    this._glow,
    this.outline = const Color(0x00FFFFFF),
  });

  final List<Color> colors;
  final Color? _glow;

  /// The soft shadow under the card.
  Color get glow => _glow ?? colors[1];

  /// A thin line around the card and the link box; see-through for most sites.
  final Color outline;

  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: colors,
  );

  /// The brand for a link's site ("youtu.be/…" → youtube), or [none].
  static SiteBrand of(String link) {
    final uri = Uri.tryParse(link.trim());
    if (uri == null || uri.host.isEmpty) return none;
    final host = uri.host.toLowerCase();
    bool on(String domain) => host == domain || host.endsWith('.$domain');
    if (on('youtube.com') || on('youtu.be')) return youtube;
    if (on('facebook.com') || on('fb.watch') || on('fb.com')) return facebook;
    if (on('instagram.com') || on('instagr.am')) return instagram;
    if (on('tiktok.com')) return tiktok;
    return none;
  }
}
