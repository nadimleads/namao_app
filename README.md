# Namao

**One link. One tap. Any video or audio, saved to your phone.**

You found a video you want to keep. Then the trouble starts: a download website buried in ads and
pop-ups, one app for YouTube, another for Facebook, another for TikTok, a converter app just to get
the sound, and a playlist you have to save one video at a time.

**Namao replaces all of them.**

- **Paste a link, tap Download.** The file lands in your phone's Download folder.
- **YouTube and about 1,800 other sites**, all in one app.
- **Just want the sound?** Namao saves it as an MP3 by itself.
- **A whole playlist** in one go.
- **No ads, no sign-ups, no account.**

## What it can do

- **Videos as MP4**, in Best, 1080p, 720p or 480p
- **Audio as MP3**, with no separate converter app
- **Whole playlists**, one video from a playlist, or just the ones you pick
- **A video already on your phone** turned into an MP3
- **English subtitles**, when the video has them
- **Background downloads** that keep going with the screen off, with a notification and a Cancel button
- **Share into the app**: in YouTube or any other app, tap Share, then Namao

## Where you can download from

- **YouTube**, including Shorts and playlists
- **Facebook** videos and Reels
- **Instagram** Reels and video posts
- **LinkedIn** video posts
- **TikTok**, **X (Twitter)**, **Vimeo**, **Dailymotion**, **Reddit**, **SoundCloud**
- Most other pages that have a video or audio you can play

## What it can't do

- Photos and pictures
- Private posts, private groups, or anything you only see when logged in
- Netflix, Prime Video, Disney+ and other paid streaming

## Install

Namao is not on the Play Store. You install it from an APK file.

1. On your phone, open the [Releases page](https://github.com/nadimleads/namao_app/releases) and download the newest `.apk` file.
2. Open the downloaded file. Android asks whether to allow installing from your browser or file manager: allow it.
3. Tap **Install**, then open Namao.

**Needs:** Android 7.0 or newer, on a 64-bit ARM phone (nearly every phone made since 2017).

## How to use it

1. Copy a video's link, or tap **Share → Namao** in the other app.
2. Choose Video or Audio, and the quality.
3. Tap **Download**.

Your files go to **Download / Video Downloader** on your phone, and they are listed in the app's
**Downloaded Files** tab, where you can play, share or delete them.

If a site suddenly stops working, open **Settings** and tap **Update Engine**. The Engine is the part
that knows how each site works, and it updates itself without a new version of the app.

## Updates

When a new version of Namao is out, the home page shows **Update now**. Tap it, and the app downloads
the new version and opens Android's installer, where you tap **Install**. Your settings and files stay.
The first time, Android asks you to allow Namao to install apps: allow it.

## Good to know

- Nothing is kept inside the app, so it never fills up your phone.
- The app has no ads and no tracking, and it has no server of its own. It talks only to the site you download from, and to GitHub to update the Engine and to look for a new version of the app.
- Download only what you have the right to download. You are responsible for how you use the app.

## Build it yourself

Namao is a [Flutter](https://flutter.dev) app. The Flutter version is pinned with [fvm](https://fvm.app)
in `.fvmrc`. Run `fvm install` once, then:

```
fvm flutter build apk --release --split-per-abi --target-platform android-arm64 --split-debug-info=build/app/outputs/symbols
```

The APK is `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`, about 52 MB. Most of that is
ffmpeg and Python.

Without a signing key of your own (`android/key.properties`), the build is signed with Android's debug
key. Such a build cannot be installed over an official release: uninstall the app first.

### Layout

| Path | What it holds |
|---|---|
| `lib/main.dart` | Starts the app |
| `lib/app/` | The frame: the app widget, theme, bottom bar and tabs, intro, and the app's name, version and links |
| `lib/engine/` | Everything that talks to Android and yt-dlp: the platform channels, download choices → yt-dlp arguments, the running download, the controller the screens listen to. No widgets |
| `lib/features/download/` | The main page and its pieces (link card, options, Download button, progress, result) |
| `lib/features/files/` | The Downloaded Files tab |
| `lib/features/settings/` | Settings, About, the support form |
| `lib/widgets/` | Pieces more than one page uses (logo, section label, pill row, info tile) |
| `android/app/src/main/kotlin/` | The Android side: runs yt-dlp and ffmpeg, keeps a download alive in the background, moves finished files into `Download/` |
| `test/` | Mirrors `lib/`; `test/support/fake_engine.dart` stands in for the Android side |

Run the checks with `fvm flutter analyze` and `fvm flutter test`.

## Built with

- [yt-dlp](https://github.com/yt-dlp/yt-dlp), which does the downloading
- [youtubedl-android](https://github.com/JunkFood02/youtubedl-android), which brings Python, yt-dlp and ffmpeg to Android
- [FFmpeg](https://ffmpeg.org), which joins video and sound and makes the MP3s
- [Flutter](https://flutter.dev)

## License

[GPL-3.0](LICENSE). You may use, change and share this app, as long as what you share stays under the
same license and its code stays open.

Developed by [Nadim N Zubary](https://github.com/nadimleads).
