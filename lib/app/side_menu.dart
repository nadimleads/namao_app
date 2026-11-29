import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/widgets/app_logo.dart';
import 'package:videodownloader/widgets/developer_credit.dart';

/// One row of the side menu.
class SideMenuItem {
  const SideMenuItem({required this.icon, required this.title, this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
}

/// The side menu opened with ☰ on the home page: the extras (About, updates, sharing, help),
/// not the main pages, which stay in the bottom bar. A frosted-glass panel over the page.
class SideMenu extends StatelessWidget {
  const SideMenu({super.key, required this.groups});

  /// Rows in groups; a thin line separates the groups.
  final List<List<SideMenuItem>> groups;

  static const _radius = Radius.circular(28);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final text = Theme.of(context).textTheme;
    final width = math.min(MediaQuery.sizeOf(context).width * 0.84, 330.0);
    return Drawer(
      width: width,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(right: _radius)),
      child: ClipRRect(
        borderRadius: const BorderRadius.horizontal(right: _radius),
        // The glass: whatever is behind shows through, blurred.
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  scheme.surface.withValues(alpha: dark ? 0.78 : 0.80),
                  scheme.surfaceContainerHigh.withValues(alpha: dark ? 0.62 : 0.66),
                ],
              ),
              border: Border(
                right: BorderSide(color: (dark ? Colors.white : Colors.black).withValues(alpha: 0.08)),
              ),
            ),
            child: SafeArea(
              right: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                    child: Row(
                      children: [
                        const AppLogo(size: 44),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppInfo.name,
                                style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              Text(
                                'Version ${AppInfo.version}',
                                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      children: [
                        for (final (i, group) in groups.indexed) ...[
                          if (i > 0)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              child: Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.5)),
                            ),
                          for (final item in group) _Row(item: item),
                        ],
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: DeveloperCredit(),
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

class _Row extends StatelessWidget {
  const _Row({required this.item});

  final SideMenuItem item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      button: true,
      label: item.subtitle == null ? item.title : '${item.title}, ${item.subtitle}',
      onTap: item.onTap,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: item.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppTheme.accent.colors.first.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Center(
                    // The icon in the app's red-to-orange.
                    child: ShaderMask(
                      blendMode: BlendMode.srcIn,
                      shaderCallback: (bounds) => AppTheme.accent.createShader(bounds),
                      child: Icon(item.icon, size: 20, color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      if (item.subtitle != null)
                        Text(
                          item.subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
