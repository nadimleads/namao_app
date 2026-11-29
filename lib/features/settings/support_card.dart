import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/engine/ytdl.dart';
import 'package:videodownloader/widgets/pill_row.dart';

enum SupportKind {
  idea('Idea', 'Feature idea', 'What would you like Namao to do?'),
  bug(
    'Bug',
    'Bug report',
    'What went wrong? Which link, and what did you choose?',
  ),
  other('Other', 'Message', 'Write your message…');

  const SupportKind(this.label, this.subject, this.hint);

  final String label;
  final String subject;
  final String hint;
}

/// Settings → Support (in a popup): a short form that opens the person's email app with a
/// message to Nadim already written (they tap Send there). No server, nothing secret in the app.
/// The bug / idea form as a floating popup in the middle of the screen (from Settings and from
/// the side menu). A Dialog moves up by itself when the keyboard opens.
Future<void> showSupportPopup(BuildContext context, {String? engineVersion}) => showDialog<void>(
      context: context,
      builder: (popup) => Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: SingleChildScrollView(
          child: SupportCard(
            engineVersion: engineVersion,
            onSent: () => Navigator.of(popup).pop(),
            onClose: () => Navigator.of(popup).pop(),
          ),
        ),
      ),
    );

class SupportCard extends StatefulWidget {
  const SupportCard({
    super.key,
    this.engineVersion,
    this.onSent,
    this.onClose,
  });

  /// Called once the email app has opened (the popup closes then).
  final VoidCallback? onSent;

  /// Shows an × in the corner that calls this (closes the popup).
  final VoidCallback? onClose;

  /// Added to the email, so bug reports say which Engine version was used.
  final String? engineVersion;

  static const email = AppInfo.supportEmail;

  /// The email's subject and text (the phone model is added on the Android side).
  static (String, String) compose(
    SupportKind kind,
    String name,
    String message,
    String? engine,
  ) {
    final from = name.trim().isEmpty ? '' : '\n\n— ${name.trim()}';
    final footer =
        '\n\n---\nSent from ${AppInfo.name}${engine == null ? '' : ', Engine $engine'}';
    return ('${AppInfo.name}: ${kind.subject}', '${message.trim()}$from$footer');
  }

  @override
  State<SupportCard> createState() => _SupportCardState();
}

class _SupportCardState extends State<SupportCard> {
  final _name = TextEditingController();
  final _message = TextEditingController();
  var _kind = SupportKind.idea;

  @override
  void initState() {
    super.initState();
    _message.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    final (subject, body) = SupportCard.compose(
      _kind,
      _name.text,
      _message.text,
      widget.engineVersion,
    );
    // Taken now: the popup (and this context) may be gone after sending.
    final messenger = ScaffoldMessenger.of(context);
    String note;
    try {
      await Ytdl.sendEmail(SupportCard.email, subject, body);
      _message.clear();
      note = 'Your email app is open. Tap Send there. Thank you!';
      widget.onSent?.call();
    } on YtdlException catch (e) {
      note = e.message;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(note)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    InputDecoration field(String hint, IconData icon) => InputDecoration(
      hintText: hint,
      isDense: true,
      prefixIcon: Icon(icon, size: 20, color: scheme.onSurfaceVariant),
      filled: true,
      fillColor: scheme.surfaceContainerHighest,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  gradient: AppTheme.accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.forum_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Report a bug or suggest an idea',
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (widget.onClose != null)
                IconButton(
                  tooltip: 'Close',
                  visualDensity: VisualDensity.compact,
                  onPressed: widget.onClose,
                  icon: Icon(
                    Icons.close_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          PillRow<SupportKind>(
            values: SupportKind.values,
            selected: _kind,
            label: (k) => k.label,
            onSelected: (k) {
              HapticFeedback.selectionClick();
              setState(() => _kind = k);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: field('Your name (optional)', Icons.person_rounded),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _message,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: field(_kind.hint, Icons.edit_note_rounded),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _message.text.trim().isEmpty ? null : _send,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text('Send via email'),
          ),
        ],
      ),
    );
  }
}
