import 'time_entry.dart';

/// Supported summary & report period frequencies.
enum PeriodFrequency { weekly, monthly }

/// Daily aggregated bucket used for charts and daily totals.
class DailyDurationBucket {
  const DailyDurationBucket({required this.day, required this.duration});

  final DateTime day;
  final Duration duration;
}

/// Aggregated report model for a specific week or month window.
class PeriodReport {
  const PeriodReport({
    required this.frequency,
    required this.rangeStart,
    required this.rangeEndExclusive,
    required this.totalDuration,
    required this.sessionCount,
    required this.activeDaysCount,
    required this.averagePerSession,
    required this.averagePerActiveDay,
    required this.dailyBuckets,
    required this.entries,
  });

  final PeriodFrequency frequency;
  final DateTime rangeStart;
  final DateTime rangeEndExclusive;
  final Duration totalDuration;
  final int sessionCount;
  final int activeDaysCount;
  final Duration averagePerSession;
  final Duration averagePerActiveDay;
  final List<DailyDurationBucket> dailyBuckets;
  final List<TimeEntry> entries;
}
