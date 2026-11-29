import 'package:flutter/material.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/widgets/app_logo.dart';
import 'package:videodownloader/widgets/developer_credit.dart';
import 'package:videodownloader/widgets/section_label.dart';

/// "About the app": a hello from Nadim, and what the app can and can't download.
/// Opened from Settings.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('About the App'),
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          children: const [
            _HelloCard(),
            SizedBox(height: 24),
            SectionLabel('From where you can download'),
            _ListCard(
              icon: Icons.public_rounded,
              lines: [
                'Not only **YouTube**: videos and audio from about **1,800 other sites** are just as easy to download',
                '**YouTube**, including Shorts and playlists',
                '**Facebook** videos and Reels',
                '**Instagram** Reels and video posts',
                '**LinkedIn** video posts',
                '**TikTok**, **X (Twitter)**, **Vimeo**, **Dailymotion**, **Reddit**, **SoundCloud**',
                'If a page has a video or audio you can play, it usually works',
              ],
            ),
            SizedBox(height: 24),
            SectionLabel('What it can do'),
            _ListCard(
              icon: Icons.check_circle_rounded,
              iconColor: AppTheme.success,
              lines: [
                'Download videos as MP4, in Best, 1080p, 720p or 480p',
                'Save just the sound as an MP3',
                'Turn a **video on your phone** into an MP3, right from the home page',
                'Add English subtitles, when the video has them',
                'Save a whole **playlist**, one video from it, or just the ones you pick',
                'Keep going in the background, even with the screen off',
                'Take links shared from other apps: tap Share, then Namao',
              ],
            ),
            SizedBox(height: 24),
            SectionLabel("What it can't do"),
            _ListCard(
              icon: Icons.block_rounded,
              lines: [
                'Photos and pictures, from Facebook, Instagram or anywhere else',
                'Posts that have only text or pictures',
                'Private posts, private groups or anything you only see when logged in',
                'Netflix, Prime Video, Disney+ and other paid streaming',
              ],
            ),
            SizedBox(height: 24),
            SectionLabel('Good to know'),
            _ListCard(
              icon: Icons.lightbulb_rounded,
              iconColor: AppTheme.warning,
              lines: [
                'Your files go to ${AppInfo.saveFolderName} on your phone',
                'If a site suddenly stops working, tap Update Engine in Settings',
                'Nothing is kept inside the app, so it never fills up your phone',
              ],
            ),
            SizedBox(height: 32),
            _SignOff(),
          ],
        ),
      ),
    );
  }
}

class _HelloCard extends StatelessWidget {
  const _HelloCard();

  // A deep plum-to-ember night, the same in light and dark mode. Eye-catching, but calm
  // to read on: soft cream text on a dark, low-glare background. (The first version was
  // white text on the bright red-to-orange gradient, which hurt to read; the second was
  // a pale wash that looked too plain.)
  static const _night = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF241A3A), Color(0xFF4A1F3D), Color(0xFF7A3327)],
    stops: [0, 0.55, 1],
  );
  static const _cream = Color(0xFFFFF4EC);
  static const _amber = Color(0xFFFFC98A);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final body = text.bodyMedium?.copyWith(color: _cream.withValues(alpha: 0.9), height: 1.5);
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: _night),
        child: Stack(
          children: [
            // Two soft glows in the app's own colours, for a little depth.
            Positioned(top: -70, right: -50, child: _glow(190, const Color(0xFFFF7A3D), 0.38)),
            Positioned(bottom: -90, left: -60, child: _glow(210, const Color(0xFFFF2D55), 0.26)),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hi, this is Nadim 👋',
                    style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(
                          text:
                              "I hope you're enjoying the app! I made Namao for myself, "
                              'my close ones and anyone who needs it, so we can save ',
                        ),
                        const TextSpan(
                          text: 'videos and audio straight to our phones.',
                          style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                        const TextSpan(text: ' '),
                        TextSpan(
                          text: 'No ads, no sign-ups.',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _amber,
                            backgroundColor: Colors.white.withValues(alpha: 0.1),
                          ),
                        ),
                        const TextSpan(
                          text:
                              ' Want just the sound from a video? No need for a separate '
                              'converter app. ',
                        ),
                        const TextSpan(
                          text: 'One app does it all.',
                          style: TextStyle(fontWeight: FontWeight.w800, color: _amber),
                        ),
                      ],
                    ),
                    style: body,
                  ),
                  const SizedBox(height: 10),
                  Text("Here's what it can do, and what it can't, so you know what to expect.", style: body),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A round patch of colour that fades out to nothing.
  static Widget _glow(double size, Color color, double strength) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [color.withValues(alpha: strength), color.withValues(alpha: 0)]),
    ),
  );
}

/// A rounded card with one line per point, each with a small icon in front.
/// Words between `**` in a line are shown in bold.
class _ListCard extends StatelessWidget {
  const _ListCard({required this.icon, required this.lines, this.iconColor});

  final IconData icon;
  final Color? iconColor;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      icon,
                      size: 18,
                      color: iconColor ?? scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          for (final (i, part) in line.split('**').indexed)
                            TextSpan(
                              text: part,
                              style: i.isOdd
                                  ? const TextStyle(fontWeight: FontWeight.w800)
                                  : null,
                            ),
                        ],
                      ),
                      style: text.bodyMedium?.copyWith(height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SignOff extends StatelessWidget {
  const _SignOff();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        const AppLogo(size: 56),
        const SizedBox(height: 14),
        Text(
          AppInfo.name,
          textAlign: TextAlign.center,
          style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(
          AppInfo.tagline,
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
        // The credit's button has its own space above and below, so no gaps here.
        const DeveloperCredit(),
        Text(
          'Version ${AppInfo.version}',
          textAlign: TextAlign.center,
          style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
