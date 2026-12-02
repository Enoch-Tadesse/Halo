import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';

/// Opens the "Contact devs" form as a bottom sheet.
Future<void> showContactDeveloperSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Contact devs',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            ContactDeveloperCard(
              embedded: true,
              onSent: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      ),
    ),
  );
}

/// "Contact developer" form: name, topic + subject, message. Sending opens the
/// user's mail app (Gmail etc.) with everything pre-filled.
class ContactDeveloperCard extends StatefulWidget {
  const ContactDeveloperCard({super.key, this.embedded = false, this.onSent});

  /// When true, renders without its own card background (e.g. in a sheet).
  final bool embedded;

  /// Called after the mail app was opened successfully.
  final VoidCallback? onSent;

  static const String developerEmail = 'henok.tadesse.dev@gmail.com';

  @override
  State<ContactDeveloperCard> createState() => _ContactDeveloperCardState();
}

class _ContactDeveloperCardState extends State<ContactDeveloperCard> {
  static const List<(String, IconData)> _topics = [
    ('New feature', Icons.lightbulb_outline_rounded),
    ('Bug report', Icons.bug_report_outlined),
    ('Improvement', Icons.auto_fix_high_rounded),
    ('Question', Icons.help_outline_rounded),
    ('Other', Icons.chat_bubble_outline_rounded),
  ];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _subjectController = TextEditingController();
  final _bodyController = TextEditingController();
  String _topic = _topics.first.$1;
  bool _sending = false;

  @override
  void dispose() {
    _nameController.dispose();
    _subjectController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  String get _platformLabel {
    if (kIsWeb) return 'Web';
    return '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
  }

  Future<void> _send() async {
    if (_sending) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();

    final name = _nameController.text.trim();
    final extra = _subjectController.text.trim();
    final subject = 'Halo – $_topic${extra.isEmpty ? '' : ': $extra'}';
    final body =
        '${_bodyController.text.trim()}\n\n'
        '— $name\n\n'
        '---\nSent from Halo ($_platformLabel)';

    String enc(String v) => Uri.encodeComponent(v);
    final mailto = Uri.parse(
      'mailto:${ContactDeveloperCard.developerEmail}'
      '?subject=${enc(subject)}&body=${enc(body)}',
    );
    final gmailWeb = Uri.parse(
      'https://mail.google.com/mail/?view=cm&fs=1'
      '&to=${enc(ContactDeveloperCard.developerEmail)}'
      '&su=${enc(subject)}&body=${enc(body)}',
    );

    setState(() => _sending = true);
    var opened = false;
    try {
      opened = await launchUrl(mailto, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      try {
        opened = await launchUrl(
          gmailWeb,
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {
        opened = false;
      }
    }
    if (!mounted) return;
    setState(() => _sending = false);

    final messenger = ScaffoldMessenger.of(context);
    if (opened) {
      _subjectController.clear();
      _bodyController.clear();
      widget.onSent?.call();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Opening your email app — tap send there.'),
        ),
      );
    } else {
      await Clipboard.setData(
        const ClipboardData(text: ContactDeveloperCard.developerEmail),
      );
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'No email app found. Address copied: '
            '${ContactDeveloperCard.developerEmail}',
          ),
        ),
      );
    }
  }

  InputDecoration _decoration(String label, {String? hint}) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color),
    );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
      hintStyle: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
      filled: true,
      fillColor: AppTheme.background,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      enabledBorder: border(AppTheme.border),
      focusedBorder: border(AppTheme.accentTeal),
      errorBorder: border(AppTheme.danger),
      focusedErrorBorder: border(AppTheme.danger),
      errorStyle: const TextStyle(color: AppTheme.danger, fontSize: 11.5),
    );
  }

  @override
  Widget build(BuildContext context) {
    const fieldText = TextStyle(fontSize: 14, color: AppTheme.textPrimary);

    return Container(
      padding: widget.embedded ? EdgeInsets.zero : const EdgeInsets.all(18),
      decoration: widget.embedded
          ? null
          : BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.border),
            ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Got an idea or found a bug? Send it straight to the developer.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _nameController,
              style: fieldText,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: _decoration('Your name'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Please enter your name'
                  : null,
            ),
            const SizedBox(height: 14),
            const Text(
              'Topic',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, icon) in _topics)
                  _TopicChip(
                    label: label,
                    icon: icon,
                    selected: _topic == label,
                    onTap: () => setState(() => _topic = label),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _subjectController,
              style: fieldText,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: _decoration(
                'Subject (optional)',
                hint: 'Short summary',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _bodyController,
              style: fieldText,
              minLines: 4,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              decoration: _decoration(
                'Message',
                hint: _topic == 'Bug report'
                    ? 'What happened, and what did you expect?'
                    : 'Tell me more…',
              ).copyWith(alignLabelWithHint: true),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Please write a message'
                  : null,
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.accentTeal,
                  foregroundColor: AppTheme.background,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _sending ? null : _send,
                icon: const Icon(Icons.send_rounded, size: 18),
                label: const Text(
                  'Send',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopicChip extends StatelessWidget {
  const _TopicChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppTheme.accentTeal : AppTheme.textSecondary;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.accentTeal.withValues(alpha: 0.12)
              : AppTheme.background,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppTheme.accentTeal.withValues(alpha: 0.5)
                : AppTheme.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppTheme.textPrimary : AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
