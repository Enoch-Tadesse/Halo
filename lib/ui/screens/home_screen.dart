import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/time_entry.dart';
import '../../services/duration_calculator.dart';
import '../../services/pdf_export_service.dart';
import '../../services/report_generator.dart';
import '../../services/update_service.dart';
import '../../state/time_tracker_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/circular_timer_ring.dart';
import '../widgets/edit_timestamp_sheet.dart';
import '../widgets/total_time_card.dart';
import '../widgets/update_dialog.dart';
import 'report_screen.dart';
import 'settings_screen.dart';

/// Primary minimal check-in / check-out screen for `Halo`.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.reportGenerator,
    required this.pdfExportService,
  });

  final TimeTrackerController controller;
  final ReportGenerator reportGenerator;
  final PdfExportService pdfExportService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdate());
  }

  /// Once per app launch: ask GitHub Releases for a newer version.
  Future<void> _checkForUpdate() async {
    final update = await UpdateService.checkForUpdate();
    if (update == null || !mounted) return;
    await showUpdateDialog(context, update);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final activeEntry = widget.controller.activeEntry;
        final isCheckedIn = activeEntry != null;
        final lastEntry = widget.controller.lastCompletedEntry;

        return Scaffold(
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 16,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 32).clamp(
                        0.0,
                        double.infinity,
                      ),
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        children: [
                          _TopHeader(
                            onOpenReports: () => _openReports(context),
                            onOpenSettings: () => _openSettings(context),
                          ),
                          const SizedBox(height: 18),
                          TotalTimeCard(
                            mode: widget.controller.totalMode,
                            savedDuration: widget.controller.activeSavedTotal,
                            isCheckedIn: isCheckedIn,
                            activeElapsed:
                                widget.controller.currentSessionElapsed,
                            weekStartDay: widget.controller.weekStartDay,
                            referenceNow: widget.controller.now,
                            onModeChanged: widget.controller.setTotalMode,
                          ),
                          const Spacer(),
                          const SizedBox(height: 18),
                          CircularTimerRing(
                            isActive: isCheckedIn,
                            checkedInAt: activeEntry?.checkedInAt,
                            nowProvider: () => widget.controller.now,
                            isBusy: widget.controller.isBusy,
                            onTap: () => _handlePrimaryTap(
                              context,
                              wasCheckedIn: isCheckedIn,
                            ),
                          ),
                          const SizedBox(height: 24),
                          if (isCheckedIn)
                            _EditableCheckInPill(
                              entry: activeEntry,
                              referenceNow: widget.controller.now,
                              onTap: () =>
                                  _editActiveCheckIn(context, activeEntry),
                            )
                          else
                            _IdleContextPill(lastCompleted: lastEntry),
                          const SizedBox(height: 16),
                          const Spacer(),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Future<void> _handlePrimaryTap(
    BuildContext context, {
    required bool wasCheckedIn,
  }) async {
    await widget.controller.toggleCheckInOut();
    if (!context.mounted) return;
    if (wasCheckedIn) {
      final last = widget.controller.lastCompletedEntry;
      final durationLabel = last == null || last.checkedOutAt == null
          ? ''
          : ' (${DurationCalculator.formatHms(last.elapsedAt(last.checkedOutAt!))})';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Checked out and saved$durationLabel'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _editActiveCheckIn(
    BuildContext context,
    TimeEntry activeEntry,
  ) async {
    final result = await EditTimestampSheet.show(
      context,
      entry: activeEntry,
      referenceNow: widget.controller.now,
      allowDelete: false,
    );
    if (result == null || !context.mounted) return;

    try {
      await widget.controller.editActiveCheckIn(result.checkedInAt);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Check-in time updated'),
          duration: Duration(seconds: 2),
        ),
      );
    } on ArgumentError catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message.toString())));
    }
  }

  Future<void> _openReports(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReportScreen(
          controller: widget.controller,
          reportGenerator: widget.reportGenerator,
          pdfExportService: widget.pdfExportService,
        ),
      ),
    );
  }

  Future<void> _openSettings(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(controller: widget.controller),
      ),
    );
  }
}

class _TopHeader extends StatelessWidget {
  const _TopHeader({required this.onOpenReports, required this.onOpenSettings});

  final VoidCallback onOpenReports;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.asset(
            'assets/icon/app_icon_small.png',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const Icon(
              Icons.schedule_rounded,
              color: AppTheme.accentTeal,
              size: 20,
            ),
          ),
        ),
        const SizedBox(width: 10),
        const Text(
          'Halo',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: AppTheme.textPrimary,
          ),
        ),
        const Spacer(),
        InkWell(
          onTap: onOpenReports,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.border),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.bar_chart_rounded,
                  size: 18,
                  color: AppTheme.accentTeal,
                ),
                SizedBox(width: 6),
                Text(
                  'Reports',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: onOpenSettings,
          borderRadius: BorderRadius.circular(12),
          child: Semantics(
            label: 'Settings',
            button: true,
            child: Container(
              width: 38,
              height: 36,
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              child: const Icon(
                Icons.settings_outlined,
                size: 18,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EditableCheckInPill extends StatelessWidget {
  const _EditableCheckInPill({
    required this.entry,
    required this.referenceNow,
    required this.onTap,
  });

  final TimeEntry entry;
  final DateTime referenceNow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sameDay =
        entry.checkedInAt.year == referenceNow.year &&
        entry.checkedInAt.month == referenceNow.month &&
        entry.checkedInAt.day == referenceNow.day;
    final dayLabel = sameDay
        ? 'Today'
        : DateFormat('MMM d').format(entry.checkedInAt);
    final timeLabel = DateFormat('h:mm a').format(entry.checkedInAt);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.login_rounded,
              size: 16,
              color: AppTheme.accentTeal,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Checked in $dayLabel, $timeLabel',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.edit_rounded,
              size: 15,
              color: AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _IdleContextPill extends StatelessWidget {
  const _IdleContextPill({required this.lastCompleted});

  final TimeEntry? lastCompleted;

  @override
  Widget build(BuildContext context) {
    if (lastCompleted == null || lastCompleted!.checkedOutAt == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: AppTheme.surface.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppTheme.borderSubtle),
        ),
        child: const Text(
          'Tap the circle whenever you start',
          style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
        ),
      );
    }

    final entry = lastCompleted!;
    final duration = entry.elapsedAt(entry.checkedOutAt!);
    final timeFmt = DateFormat('h:mm a');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.border),
      ),
      child: Text(
        'Last: ${DurationCalculator.formatTotalHms(duration)}  •  ${timeFmt.format(entry.checkedInAt)} – ${timeFmt.format(entry.checkedOutAt!)}',
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 12.5,
          color: AppTheme.textSecondary,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
