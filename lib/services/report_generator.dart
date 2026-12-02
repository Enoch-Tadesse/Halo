import '../data/time_entry_repository.dart';
import '../models/period_report.dart';
import '../models/time_entry.dart';
import 'duration_calculator.dart';

/// Builds aggregated weekly or monthly reports from local [TimeEntry] records.
class ReportGenerator {
  ReportGenerator(this._repository);

  final TimeEntryRepository _repository;

  /// Generates a [PeriodReport] for the period containing [anchorDate].
  Future<PeriodReport> generate({
    required PeriodFrequency frequency,
    required DateTime anchorDate,
    required int weekStartDay,
  }) async {
    final DateTime rangeStart;
    final DateTime rangeEnd;
    if (frequency == PeriodFrequency.weekly) {
      rangeStart = DurationCalculator.startOfWeek(anchorDate, weekStartDay);
      rangeEnd = DurationCalculator.endOfWeekExclusive(
        anchorDate,
        weekStartDay,
      );
    } else {
      rangeStart = DurationCalculator.startOfMonth(anchorDate);
      rangeEnd = DurationCalculator.endOfMonthExclusive(anchorDate);
    }

    final entries = await _repository.getEntriesOverlappingRange(
      rangeStart,
      rangeEnd,
      completedOnly: true,
    );

    return buildFromEntries(
      frequency: frequency,
      rangeStart: rangeStart,
      rangeEndExclusive: rangeEnd,
      entries: entries,
    );
  }

  /// Pure aggregation helper suitable for unit testing without SQLite.
  static PeriodReport buildFromEntries({
    required PeriodFrequency frequency,
    required DateTime rangeStart,
    required DateTime rangeEndExclusive,
    required List<TimeEntry> entries,
  }) {
    final dailyBuckets = <DailyDurationBucket>[];
    var totalDuration = Duration.zero;
    var activeDaysCount = 0;

    var cursor = DurationCalculator.dateOnly(rangeStart);
    final endDay = DurationCalculator.dateOnly(rangeEndExclusive);
    while (cursor.isBefore(endDay)) {
      final nextDay = DateTime(cursor.year, cursor.month, cursor.day + 1);
      final dayDuration = DurationCalculator.sumOverlap(
        entries,
        cursor,
        nextDay,
      );
      dailyBuckets.add(DailyDurationBucket(day: cursor, duration: dayDuration));
      if (dayDuration > Duration.zero) {
        activeDaysCount++;
      }
      totalDuration += dayDuration;
      cursor = nextDay;
    }

    final sessionCount = entries.length;
    final avgSession = sessionCount == 0
        ? Duration.zero
        : Duration(seconds: totalDuration.inSeconds ~/ sessionCount);
    final avgActiveDay = activeDaysCount == 0
        ? Duration.zero
        : Duration(seconds: totalDuration.inSeconds ~/ activeDaysCount);

    final sortedEntries = List<TimeEntry>.from(entries)
      ..sort((a, b) => b.checkedInAt.compareTo(a.checkedInAt));

    return PeriodReport(
      frequency: frequency,
      rangeStart: rangeStart,
      rangeEndExclusive: rangeEndExclusive,
      totalDuration: totalDuration,
      sessionCount: sessionCount,
      activeDaysCount: activeDaysCount,
      averagePerSession: avgSession,
      averagePerActiveDay: avgActiveDay,
      dailyBuckets: dailyBuckets,
      entries: sortedEntries,
    );
  }
}
