import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:videodownloader/engine/app_updater.dart';
import 'package:videodownloader/engine/download_controller.dart';
import 'package:videodownloader/engine/download_options.dart';
import 'package:videodownloader/engine/options_store.dart';
import 'package:videodownloader/features/download/widgets/app_header.dart';
import 'package:videodownloader/features/download/widgets/convert_button.dart';
import 'package:videodownloader/features/download/widgets/download_button.dart';
import 'package:videodownloader/features/download/widgets/engine_error.dart';
import 'package:videodownloader/features/download/widgets/link_card.dart';
import 'package:videodownloader/features/download/widgets/options_form.dart';
import 'package:videodownloader/features/download/widgets/outcome_card.dart';
import 'package:videodownloader/features/download/widgets/playlist_picker.dart';
import 'package:videodownloader/features/download/widgets/progress_card.dart';
import 'package:videodownloader/features/download/widgets/update_card.dart';
import 'package:videodownloader/widgets/developer_credit.dart';

/// The main page: the link, what to download, the Download button, and the progress
/// or result of the download that follows.
class DownloadScreen extends StatefulWidget {
  const DownloadScreen({super.key, required this.controller, this.updater, this.onAbout, this.onConvert});

  final DownloadController controller;

  /// Newer versions of the app itself: "Update now" shows under the header when one is out.
  final AppUpdater? updater;

  /// Opens "About the App" (the page lives in Settings, so the app shell provides this).
  final VoidCallback? onAbout;

  /// "Convert a video to audio" was tapped: pick a video on the phone and make an MP3 from it.
  /// Without it, the row isn't shown.
  final VoidCallback? onConvert;

  @override
  State<DownloadScreen> createState() => _DownloadScreenState();
}

class _DownloadScreenState extends State<DownloadScreen> {
  final _link = TextEditingController();
  DownloadOptions _options = const DownloadOptions();

  /// The link as it was last time it changed (the box also reports cursor moves).
  String _lastLink = '';

  DownloadController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _link.addListener(_linkChanged);
    _c.sharedText.addListener(_takeShared);
    _takeShared();
    _loadOptions();
  }

  @override
  void dispose() {
    _c.sharedText.removeListener(_takeShared);
    _link.dispose();
    super.dispose();
  }

  void _linkChanged() {
    final url = _link.text.trim();
    if (url != _lastLink) {
      _lastLink = url;
      // Ticked videos belong to the playlist they were ticked in.
      if (_options.playlistItems != null) _options = _options.copyWith(playlist: false);
    }
    setState(() {});
  }

  /// "Pick videos": the popup lists the playlist's videos to tick. All of them ticked is
  /// the same as "All videos".
  Future<void> _pickVideos() async {
    final url = _link.text.trim();
    final pick = await showPlaylistPicker(
      context,
      load: () => _c.playlist(url),
      picked: _options.playlistPositions,
    );
    // Closed, or another link arrived meanwhile (shared from another app).
    if (pick == null || !mounted || _link.text.trim() != url) return;
    HapticFeedback.selectionClick();
    setState(() => _options = _options.withPlaylistItems(
      pick.positions.length == pick.total ? null : DownloadOptions.positionsText(pick.positions),
    ));
  }

  /// A link arrived through "Share" from another app: put it in the link box.
  void _takeShared() {
    final text = _c.sharedText.value;
    if (text == null) return;
    _c.sharedText.value = null;
    _link.text = extractLink(text);
    if (_c.job != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _snack('Link added. It can start when this download finishes.');
        }
      });
    }
  }

  /// Starts with the choices used last time (the defaults if there are none).
  Future<void> _loadOptions() async {
    final saved = await OptionsStore.load();
    if (saved == null || !mounted) return;
    setState(() => _options = saved.copyWith(playlist: _options.playlist));
  }

  void _setOptions(DownloadOptions o) {
    setState(() => _options = o);
    OptionsStore.save(o);
  }

  LinkKind get _linkKind => classifyLink(_link.text);

  /// The options actually used: a playlist-only link always downloads the playlist,
  /// a link without a playlist never does.
  DownloadOptions get _effectiveOptions => switch (_linkKind) {
    LinkKind.playlistOnly => _options.copyWith(playlist: true),
    LinkKind.videoInPlaylist => _options,
    _ => _options.copyWith(playlist: false),
  };

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) {
      _snack('Clipboard is empty');
      return;
    }
    _link.text = extractLink(text);
  }

  void _download() {
    HapticFeedback.mediumImpact();
    final url = _link.text.trim();
    if (!RegExp(r'^https?://').hasMatch(url)) {
      _snack('Paste a link that starts with http:// or https://');
      return;
    }
    final options = _effectiveOptions;
    if (!options.playlistItemsOk) {
      _snack('Tap Pick videos and tick the ones you want');
      return;
    }
    FocusScope.of(context).unfocus();
    _c.download(url, options);
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  static Widget _side(Widget child, {Key? key}) => Padding(
    key: key,
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final job = _c.job;
        final outcome = _c.lastOutcome;
        return Scaffold(
          body: SafeArea(
            // The list runs down behind the gesture bar, so the button's glow isn't cut off.
            bottom: false,
            // Side padding sits inside each piece, so glows aren't cut off at the edges.
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.only(top: 16),
                  sliver: SliverList.list(
                    children: [
                      _side(AppHeader(onAbout: widget.onAbout)),
                      // Only when a newer version of the app is out; takes no room otherwise.
                      if (widget.updater != null)
                        UpdateCard(
                          updater: widget.updater!,
                          busy: job != null,
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                        ),
                      if (_c.engine == EngineState.failed) ...[
                        _side(EngineError(message: _c.engineMessage)),
                      ],
                      _side(
                        LinkCard(
                          controller: _link,
                          enabled: job == null,
                          linkKind: _linkKind,
                          onPaste: _paste,
                        ),
                      ),
                      // Right under the link card: the other way to get audio, from a video
                      // that is already on the phone. Hidden while something is running.
                      if (widget.onConvert != null && job == null)
                        _side(ConvertButton(onPressed: widget.onConvert!)),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 350),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: SizeTransition(
                            sizeFactor: animation,
                            alignment: Alignment.topCenter,
                            child: child,
                          ),
                        ),
                        child: job != null
                            ? _side(
                                key: const ValueKey('progress'),
                                ProgressCard(job: job, onCancel: _c.cancel),
                              )
                            : _side(
                                key: const ValueKey('options'),
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (outcome != null) ...[
                                      OutcomeCard(
                                        outcome: outcome,
                                        onClose: _c.clearOutcome,
                                        // Same link, same options as are on screen now.
                                        onRetry:
                                            !outcome.fromPhone &&
                                                _c.canDownload &&
                                                _link.text.trim().isNotEmpty
                                            ? _download
                                            : null,
                                      ),
                                      const SizedBox(height: 24),
                                    ],
                                    PlaylistChoice(
                                      options: _options,
                                      linkKind: _linkKind,
                                      onChanged: (o) =>
                                          setState(() => _options = o),
                                      onPick: _pickVideos,
                                    ),
                                    // Chosen right before downloading; remembered for next time.
                                    OptionsForm(
                                      options: _options,
                                      onChanged: _setOptions,
                                    ),
                                    const SizedBox(height: 28),
                                    DownloadButton(
                                      onPressed:
                                          _c.canDownload &&
                                              _link.text.trim().isNotEmpty
                                          ? _download
                                          : null,
                                      waiting:
                                          _c.engine == EngineState.starting ||
                                          _c.engine == EngineState.updating,
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                // "Developed by", pushed to the bottom when the page is short.
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.only(
                        bottom: 8 + MediaQuery.paddingOf(context).bottom,
                      ),
                      child: const DeveloperCredit(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
