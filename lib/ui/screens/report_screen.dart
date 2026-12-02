import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../models/period_report.dart';
import '../../models/time_entry.dart';
import '../../services/duration_calculator.dart';
import '../../services/pdf_export_service.dart';
import '../../services/report_generator.dart';
import '../../state/time_tracker_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/edit_timestamp_sheet.dart';
import '../widgets/period_bar_chart.dart';

/// Weekly / Monthly report generator screen with configurable week start day,
/// daily chart, editable session log, and offline PDF export.
class ReportScreen extends StatefulWidget {
  const ReportScreen({
    super.key,
    required this.controller,
    required this.reportGenerator,
    required this.pdfExportService,
  });

  final TimeTrackerController controller;
  final ReportGenerator reportGenerator;
  final PdfExportService pdfExportService;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late DateTime _anchorDate;
  PeriodReport? _report;
  bool _loading = true;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _anchorDate = widget.controller.now;
    _loadReport();
  }

  Future<void> _loadReport() async {
    setState(() => _loading = true);
    final report = await widget.reportGenerator.generate(
      frequency: widget.controller.reportFrequency,
      anchorDate: _anchorDate,
      weekStartDay: widget.controller.weekStartDay,
    );
    if (!mounted) return;
    setState(() {
      _report = report;
      _loading = false;
    });
  }

  Future<void> _changeFrequency(PeriodFrequency frequency) async {
    await widget.controller.setReportFrequency(frequency);
    _anchorDate = widget.controller.now;
    await _loadReport();
  }

  Future<void> _toggleWeekStartDay() async {
    final next = widget.controller.weekStartDay == DateTime.monday
        ? DateTime.sunday
        : DateTime.monday;
    await widget.controller.setWeekStartDay(next);
    await _loadReport();
  }

  void _stepPeriod(int delta) {
    final freq = widget.controller.reportFrequency;
    setState(() {
      if (freq == PeriodFrequency.weekly) {
        _anchorDate = DateTime(
          _anchorDate.year,
          _anchorDate.month,
          _anchorDate.day + (7 * delta),
        );
      } else {
        _anchorDate = DateTime(_anchorDate.year, _anchorDate.month + delta, 1);
      }
    });
    _loadReport();
  }

  bool get _canGoForward {
    final now = widget.controller.now;
    final freq = widget.controller.reportFrequency;
    if (freq == PeriodFrequency.weekly) {
      final currentWeekStart = DurationCalculator.startOfWeek(
        now,
        widget.controller.weekStartDay,
      );
      final selectedWeekStart = DurationCalculator.startOfWeek(
        _anchorDate,
        widget.controller.weekStartDay,
      );
      return selectedWeekStart.isBefore(currentWeekStart);
    }
    final currentMonthStart = DurationCalculator.startOfMonth(now);
    final selectedMonthStart = DurationCalculator.startOfMonth(_anchorDate);
    return selectedMonthStart.isBefore(currentMonthStart);
  }

  Future<void> _exportPdf() async {
    final report = _report;
    if (report == null || _exporting) return;

    setState(() => _exporting = true);
    try {
      final filePath = await widget.pdfExportService.exportReport(report);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('PDF saved: $filePath')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not export PDF: $e')));
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  Future<void> _editEntry(TimeEntry entry) async {
    final result = await EditTimestampSheet.show(
      context,
      entry: entry,
      referenceNow: widget.controller.now,
      allowDelete: true,
    );
    if (result == null || !mounted) return;

    if (result.deleted && entry.id != null) {
      await widget.controller.deleteSavedEntry(entry.id!);
      await _loadReport();
      return;
    }

    try {
      await widget.controller.updateSavedEntry(
        entry.copyWith(
          checkedInAt: result.checkedInAt,
          checkedOutAt: result.checkedOutAt,
        ),
      );
      await _loadReport();
    } on ArgumentError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final freq = widget.controller.reportFrequency;
    final weekStartLabel = widget.controller.weekStartDay == DateTime.monday
        ? 'Mon'
        : 'Sun';

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Reports',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: TextButton.icon(
              onPressed: _toggleWeekStartDay,
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.textSecondary,
              ),
              icon: const Icon(Icons.calendar_view_week_rounded, size: 17),
              label: Text(
                'Week: $weekStartLabel',
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              tooltip: 'Export PDF',
              onPressed: (_report == null || _exporting) ? null : _exportPdf,
              icon: _exporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.accentTeal,
                      ),
                    )
                  : const Icon(
                      Icons.picture_as_pdf_rounded,
                      color: AppTheme.accentTeal,
                    ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading && _report == null
            ? const Center(
                child: CircularProgressIndicator(color: AppTheme.accentTeal),
              )
            : RefreshIndicator(
                color: AppTheme.accentTeal,
                onRefresh: _loadReport,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  children: [
                    _FrequencySelector(
                      frequency: freq,
                      onChanged: _changeFrequency,
                    ),
                    const SizedBox(height: 14),
                    if (_report != null) ...[
                      _PeriodNavigator(
                        report: _report!,
                        canGoForward: _canGoForward,
                        onPrevious: () => _stepPeriod(-1),
                        onNext: () => _stepPeriod(1),
                      ),
                      const SizedBox(height: 16),
                      _MetricsGrid(report: _report!),
                      const SizedBox(height: 16),
                      PeriodBarChart(report: _report!),
                      const SizedBox(height: 22),
                      Row(
                        children: [
                          const Text(
                            'SESSION LOG',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.2,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: _exporting ? null : _exportPdf,
                            icon: const Icon(Icons.download_rounded, size: 16),
                            label: const Text('Export PDF'),
                            style: TextButton.styleFrom(
                              foregroundColor: AppTheme.accentTeal,
                              textStyle: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_report!.entries.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 34),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppTheme.border),
                          ),
                          child: const Text(
                            'No completed sessions in this period',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        )
                      else
                        ..._report!.entries.map(
                          (entry) => _SessionRow(
                            entry: entry,
                            report: _report!,
                            onTap: () => _editEntry(entry),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}

class _FrequencySelector extends StatelessWidget {
  const _FrequencySelector({required this.frequency, required this.onChanged});

  final PeriodFrequency frequency;
  final ValueChanged<PeriodFrequency> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          _tab(
            label: 'Weekly',
            selected: frequency == PeriodFrequency.weekly,
            onTap: () => onChanged(PeriodFrequency.weekly),
          ),
          _tab(
            label: 'Monthly',
            selected: frequency == PeriodFrequency.monthly,
            onTap: () => onChanged(PeriodFrequency.monthly),
          ),
        ],
      ),
    );
  }

  Widget _tab({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppTheme.surfaceElevated : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppTheme.textPrimary : AppTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _PeriodNavigator extends StatelessWidget {
  const _PeriodNavigator({
    required this.report,
    required this.canGoForward,
    required this.onPrevious,
    required this.onNext,
  });

  final PeriodReport report;
  final bool canGoForward;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final label = report.frequency == PeriodFrequency.weekly
        ? DurationCalculator.formatWeekRange(
            report.rangeStart,
            report.rangeEndExclusive,
          )
        : DurationCalculator.formatMonthLabel(report.rangeStart);

    return Row(
      children: [
        IconButton(
          onPressed: onPrevious,
          style: IconButton.styleFrom(
            backgroundColor: AppTheme.surface,
            side: const BorderSide(color: AppTheme.border),
          ),
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
        IconButton(
          onPressed: canGoForward ? onNext : null,
          style: IconButton.styleFrom(
            backgroundColor: AppTheme.surface,
            side: const BorderSide(color: AppTheme.border),
          ),
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

class _MetricsGrid extends StatelessWidget {
  const _MetricsGrid({required this.report});

  final PeriodReport report;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricTile(
                label: 'TOTAL SAVED',
                value: DurationCalculator.formatTotalHms(report.totalDuration),
                highlight: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricTile(
                label: 'SESSIONS',
                value: '${report.sessionCount}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MetricTile(
                label: 'ACTIVE DAYS',
                value: '${report.activeDaysCount}',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricTile(
                label: 'AVG / ACTIVE DAY',
                value: DurationCalculator.formatTotalHms(
                  report.averagePerActiveDay,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: highlight
              ? AppTheme.accentTeal.withValues(alpha: 0.35)
              : AppTheme.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.1,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: highlight ? AppTheme.accentTeal : AppTheme.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({
    required this.entry,
    required this.report,
    required this.onTap,
  });

  final TimeEntry entry;
  final PeriodReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('EEE, MMM d');
    final timeFmt = DateFormat('h:mm a');
    final duration = DurationCalculator.overlapDuration(
      entry,
      report.rangeStart,
      report.rangeEndExclusive,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dateFmt.format(entry.checkedInAt),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${timeFmt.format(entry.checkedInAt)}  →  ${entry.checkedOutAt == null ? 'Active' : timeFmt.format(entry.checkedOutAt!)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                DurationCalculator.formatHms(duration),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.accentTeal,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppTheme.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
