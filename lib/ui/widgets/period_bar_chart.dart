import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../models/period_report.dart';
import '../theme/app_theme.dart';

/// Minimal dark-mode vertical bar chart for daily totals inside a report period.
class PeriodBarChart extends StatelessWidget {
  const PeriodBarChart({super.key, required this.report});

  final PeriodReport report;

  @override
  Widget build(BuildContext context) {
    final buckets = report.dailyBuckets;
    if (buckets.isEmpty) {
      return const SizedBox.shrink();
    }

    final maxMinutes = buckets.fold<int>(
      0,
      (prev, b) => math.max(prev, b.duration.inMinutes),
    );
    final scaleMaxMinutes = math.max(60, maxMinutes);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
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
              const Expanded(
                child: Text(
                  'DAILY BREAKDOWN',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Peak: ${(scaleMaxMinutes / 60).toStringAsFixed(1)}h',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 120,
            child: CustomPaint(
              size: const Size(double.infinity, 120),
              painter: _BarChartPainter(
                buckets: buckets,
                scaleMaxMinutes: scaleMaxMinutes,
              ),
            ),
          ),
          const SizedBox(height: 8),
          _buildAxisLabels(buckets),
        ],
      ),
    );
  }

  Widget _buildAxisLabels(List<DailyDurationBucket> buckets) {
    if (report.frequency == PeriodFrequency.weekly) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: buckets
            .map(
              (b) => Expanded(
                child: Text(
                  DateFormat('E').format(b.day).substring(0, 1),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
            .toList(),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          '1',
          style: TextStyle(fontSize: 10.5, color: AppTheme.textMuted),
        ),
        Text(
          '${(buckets.length / 2).round()}',
          style: const TextStyle(fontSize: 10.5, color: AppTheme.textMuted),
        ),
        Text(
          '${buckets.length}',
          style: const TextStyle(fontSize: 10.5, color: AppTheme.textMuted),
        ),
      ],
    );
  }
}

class _BarChartPainter extends CustomPainter {
  _BarChartPainter({required this.buckets, required this.scaleMaxMinutes});

  final List<DailyDurationBucket> buckets;
  final int scaleMaxMinutes;

  @override
  void paint(Canvas canvas, Size size) {
    final baselinePaint = Paint()
      ..color = AppTheme.borderSubtle
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - 1),
      Offset(size.width, size.height - 1),
      baselinePaint,
    );

    final count = buckets.length;
    if (count == 0) return;

    final slotWidth = size.width / count;
    final barWidth = math.min(18.0, math.max(4.0, slotWidth * 0.52));

    for (var i = 0; i < count; i++) {
      final minutes = buckets[i].duration.inMinutes;
      final ratio = (minutes / scaleMaxMinutes).clamp(0.0, 1.0);
      final left = (i * slotWidth) + (slotWidth - barWidth) / 2;

      // Subtle background track bar.
      final bgRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 0, barWidth, size.height - 2),
        const Radius.circular(6),
      );
      canvas.drawRRect(
        bgRect,
        Paint()..color = AppTheme.surfaceElevated.withValues(alpha: 0.45),
      );

      if (minutes > 0) {
        final barHeight = math.max(6.0, ratio * (size.height - 4));
        final top = (size.height - 2) - barHeight;
        final fgRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, barWidth, barHeight),
          const Radius.circular(6),
        );
        final shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [AppTheme.accentTeal, AppTheme.accentCyan],
        ).createShader(fgRect.outerRect);
        canvas.drawRRect(fgRect, Paint()..shader = shader);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) {
    return oldDelegate.buckets != buckets ||
        oldDelegate.scaleMaxMinutes != scaleMaxMinutes;
  }
}
