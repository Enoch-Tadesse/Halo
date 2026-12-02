import 'package:material_ui/material_ui.dart';

import '../../models/period_report.dart';
import '../../services/duration_calculator.dart';
import '../theme/app_theme.dart';

/// Displays the saved total time (defaulting to current month, toggleable to
/// current week) plus a live `+ HH:MM:SS active` pill while checked in.
class TotalTimeCard extends StatelessWidget {
  const TotalTimeCard({
    super.key,
    required this.mode,
    required this.savedDuration,
    required this.isCheckedIn,
    required this.activeElapsed,
    required this.weekStartDay,
    required this.referenceNow,
    required this.onModeChanged,
  });

  final PeriodFrequency mode;
  final Duration savedDuration;
  final bool isCheckedIn;
  final Duration activeElapsed;
  final int weekStartDay;
  final DateTime referenceNow;
  final ValueChanged<PeriodFrequency> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final isMonth = mode == PeriodFrequency.monthly;
    final periodTitle = isMonth ? 'CURRENT MONTH' : 'CURRENT WEEK';
    final periodSubtitle = isMonth
        ? DurationCalculator.formatMonthLabel(
            DurationCalculator.startOfMonth(referenceNow),
          )
        : DurationCalculator.formatWeekRange(
            DurationCalculator.startOfWeek(referenceNow, weekStartDay),
            DurationCalculator.endOfWeekExclusive(referenceNow, weekStartDay),
          );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      periodTitle,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.2,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      periodSubtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              _PeriodTogglePill(mode: mode, onChanged: onModeChanged),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    DurationCalculator.formatTotalHms(savedDuration),
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      color: AppTheme.textPrimary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'saved',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          if (isCheckedIn) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.accentTeal.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppTheme.accentTeal.withValues(alpha: 0.25),
                ),
              ),
              child: Text(
                '+ ${DurationCalculator.formatHms(activeElapsed)} active',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.accentTeal,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PeriodTogglePill extends StatelessWidget {
  const _PeriodTogglePill({required this.mode, required this.onChanged});

  final PeriodFrequency mode;
  final ValueChanged<PeriodFrequency> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _segment(
            label: 'Month',
            selected: mode == PeriodFrequency.monthly,
            onTap: () => onChanged(PeriodFrequency.monthly),
          ),
          _segment(
            label: 'Week',
            selected: mode == PeriodFrequency.weekly,
            onTap: () => onChanged(PeriodFrequency.weekly),
          ),
        ],
      ),
    );
  }

  Widget _segment({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppTheme.surfaceElevated : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? AppTheme.textPrimary : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}
