import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/period_report.dart';
import '../../services/csv_service.dart';
import '../../services/update_service.dart';
import '../../state/time_tracker_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/contact_developer_card.dart';
import '../widgets/update_dialog.dart';

/// Settings: local data export/import (CSV), timing & reporting preferences,
/// and a contact-the-developer form.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});

  final TimeTrackerController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Settings',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.accentTeal,
                  ),
                  onPressed: () => showContactDeveloperSheet(context),
                  icon: const Icon(Icons.mail_outline_rounded, size: 18),
                  label: const Text(
                    'Contact devs',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                const _SectionTitle('YOUR DATA'),
                const SizedBox(height: 10),
                _DataCard(controller: controller),
                const SizedBox(height: 24),
                const _SectionTitle('PREFERENCES'),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _OptionRow<PeriodFrequency>(
                        title: 'Home Total View',
                        subtitle: 'Summary card default period',
                        value: controller.totalMode,
                        leftLabel: 'Month',
                        leftValue: PeriodFrequency.monthly,
                        rightLabel: 'Week',
                        rightValue: PeriodFrequency.weekly,
                        onChanged: controller.setTotalMode,
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Divider(),
                      ),
                      _OptionRow<PeriodFrequency>(
                        title: 'Report Cadence',
                        subtitle: 'Default generator period',
                        value: controller.reportFrequency,
                        leftLabel: 'Monthly',
                        leftValue: PeriodFrequency.monthly,
                        rightLabel: 'Weekly',
                        rightValue: PeriodFrequency.weekly,
                        onChanged: controller.setReportFrequency,
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Divider(),
                      ),
                      _OptionRow<int>(
                        title: 'Week Starts On',
                        subtitle: 'Used for weekly totals & reports',
                        value: controller.weekStartDay,
                        leftLabel: 'Mon',
                        leftValue: DateTime.monday,
                        rightLabel: 'Sun',
                        rightValue: DateTime.sunday,
                        onChanged: controller.setWeekStartDay,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const _AboutRow(),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AboutRow extends StatefulWidget {
  const _AboutRow();

  @override
  State<_AboutRow> createState() => _AboutRowState();
}

class _AboutRowState extends State<_AboutRow> {
  String? _version;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    UpdateService.currentVersion()
        .then((v) {
          if (mounted) setState(() => _version = v);
        })
        .catchError((Object _) {});
  }

  Future<void> _check() async {
    setState(() => _checking = true);
    final update = await UpdateService.checkForUpdate();
    if (!mounted) return;
    setState(() => _checking = false);
    if (update != null) {
      await showUpdateDialog(context, update);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("You're on the latest version.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Halo${_version == null ? '' : ' v$_version'}',
            style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
          ),
        ),
        if (UpdateService.isSupported)
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: AppTheme.accentTeal),
            onPressed: _checking ? null : _check,
            icon: _checking
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.accentTeal,
                    ),
                  )
                : const Icon(Icons.system_update_rounded, size: 17),
            label: const Text('Check for updates'),
          ),
      ],
    );
  }
}

class _DataCard extends StatefulWidget {
  const _DataCard({required this.controller});

  final TimeTrackerController controller;

  @override
  State<_DataCard> createState() => _DataCardState();
}

class _DataCardState extends State<_DataCard> {
  bool _working = false;

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _export() async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final csv = await widget.controller.exportCsv();
      final rowCount = '\n'.allMatches(csv).length - 1;
      if (rowCount <= 0) {
        _snack('Nothing to export yet — check in first.');
        return;
      }
      final stamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Save Halo export',
        fileName: 'halo_export_$stamp.csv',
        bytes: Uint8List.fromList(utf8.encode(csv)),
        mimeType: 'text/csv',
      );
      if (!mounted || saved == null) return;
      _snack('Exported $rowCount session${rowCount == 1 ? '' : 's'} to CSV');
    } catch (e) {
      if (mounted) _snack('Could not export: $e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _import() async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: 'Choose a Halo CSV file',
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final result = await widget.controller.importCsv(
        utf8.decode(bytes, allowMalformed: true),
      );
      if (!mounted) return;
      final parts = <String>[
        'Imported ${result.imported} session${result.imported == 1 ? '' : 's'}',
        if (result.skipped > 0) '${result.skipped} already existed',
        if (result.invalid > 0) '${result.invalid} unreadable',
      ];
      _snack(parts.join(' • '));
    } on CsvFormatException catch (e) {
      if (mounted) _snack(e.message);
    } catch (e) {
      if (mounted) _snack('Could not import: $e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppTheme.accentTeal.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.phone_android_rounded,
                  color: AppTheme.accentTeal,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Stored on this device',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Export a CSV to back up or open in a spreadsheet',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.accentTeal,
                    foregroundColor: AppTheme.background,
                    minimumSize: const Size.fromHeight(44),
                    shape: buttonShape,
                  ),
                  onPressed: _working ? null : _export,
                  icon: const Icon(Icons.file_download_outlined, size: 18),
                  label: const Text(
                    'Export CSV',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.accentTeal,
                    side: const BorderSide(color: AppTheme.border),
                    minimumSize: const Size.fromHeight(44),
                    shape: buttonShape,
                  ),
                  onPressed: _working ? null : _import,
                  icon: const Icon(Icons.file_upload_outlined, size: 18),
                  label: const Text(
                    'Import CSV',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Import adds sessions from a Halo CSV and skips ones you already have.',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: AppTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.2,
        color: AppTheme.textSecondary,
      ),
    );
  }
}

class _OptionRow<T> extends StatelessWidget {
  const _OptionRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.leftLabel,
    required this.leftValue,
    required this.rightLabel,
    required this.rightValue,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final T value;
  final String leftLabel;
  final T leftValue;
  final String rightLabel;
  final T rightValue;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: AppTheme.background,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _chip(leftLabel, value == leftValue, () => onChanged(leftValue)),
              _chip(
                rightLabel,
                value == rightValue,
                () => onChanged(rightValue),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppTheme.surfaceElevated : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppTheme.textPrimary : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}
