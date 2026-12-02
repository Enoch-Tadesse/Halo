import 'package:intl/intl.dart';

import '../models/time_entry.dart';

/// Represents the current circular milestone lap while checked in.
class MilestoneProgress {
  const MilestoneProgress({
    required this.label,
    required this.targetDuration,
    required this.progress,
    required this.stageIndex,
    required this.cycle,
  });

  final String label;
  final Duration targetDuration;
  final double progress;
  final int stageIndex;
  final int cycle;
}

class _MilestoneDef {
  const _MilestoneDef(this.label, this.duration);
  final String label;
  final Duration duration;
}

/// Pure date, period-range, milestone, and duration clipping utilities.
class DurationCalculator {
  const DurationCalculator._();

  static const List<_MilestoneDef> _milestoneLadder = [
    _MilestoneDef('1m', Duration(minutes: 1)),
    _MilestoneDef('10m', Duration(minutes: 10)),
    _MilestoneDef('25m', Duration(minutes: 25)),
    _MilestoneDef('1h', Duration(hours: 1)),
    _MilestoneDef('2h', Duration(hours: 2)),
  ];

  /// Computes the active milestone ring progress for [elapsed]:
  /// 1m -> 10m -> 25m -> 1h -> 2h -> back to 1m.
  static MilestoneProgress milestoneForElapsed(Duration elapsed) {
    final safeUs = elapsed.isNegative ? 0 : elapsed.inMicroseconds;
    final cycleDurationUs = _milestoneLadder.fold<int>(
      0,
      (sum, item) => sum + item.duration.inMicroseconds,
    );

    final cycle = (safeUs ~/ cycleDurationUs) + 1;
    var remainingUs = safeUs % cycleDurationUs;

    for (var i = 0; i < _milestoneLadder.length; i++) {
      final def = _milestoneLadder[i];
      final targetUs = def.duration.inMicroseconds;
      if (remainingUs < targetUs) {
        return MilestoneProgress(
          label: def.label,
          targetDuration: def.duration,
          progress: (remainingUs / targetUs).clamp(0.0, 1.0),
          stageIndex: i,
          cycle: cycle,
        );
      }
      remainingUs -= targetUs;
    }

    const fallback = _MilestoneDef('1m', Duration(minutes: 1));
    return MilestoneProgress(
      label: fallback.label,
      targetDuration: fallback.duration,
      progress: 0.0,
      stageIndex: 0,
      cycle: cycle,
    );
  }

  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static DateTime startOfMonth(DateTime date) =>
      DateTime(date.year, date.month, 1);

  static DateTime endOfMonthExclusive(DateTime date) =>
      DateTime(date.year, date.month + 1, 1);

  static DateTime startOfWeek(DateTime date, int weekStartDay) {
    final normalized = dateOnly(date);
    final diff = (normalized.weekday - weekStartDay + 7) % 7;
    return DateTime(normalized.year, normalized.month, normalized.day - diff);
  }

  static DateTime endOfWeekExclusive(DateTime date, int weekStartDay) {
    final start = startOfWeek(date, weekStartDay);
    return DateTime(start.year, start.month, start.day + 7);
  }

  /// Clips [entry] to `[rangeStart, rangeEndExclusive)` so midnight-crossing
  /// sessions attribute exact duration to each week or month.
  static Duration overlapDuration(
    TimeEntry entry,
    DateTime rangeStart,
    DateTime rangeEndExclusive, {
    DateTime? referenceNow,
  }) {
    final entryStart = entry.checkedInAt;
    final entryEnd = entry.checkedOutAt ?? (referenceNow ?? DateTime.now());

    final clippedStart = entryStart.isAfter(rangeStart)
        ? entryStart
        : rangeStart;
    final clippedEnd = entryEnd.isBefore(rangeEndExclusive)
        ? entryEnd
        : rangeEndExclusive;

    if (!clippedEnd.isAfter(clippedStart)) {
      return Duration.zero;
    }
    return clippedEnd.difference(clippedStart);
  }

  /// Sums clipped durations across all [entries] within `[rangeStart, rangeEndExclusive)`.
  static Duration sumOverlap(
    Iterable<TimeEntry> entries,
    DateTime rangeStart,
    DateTime rangeEndExclusive, {
    DateTime? referenceNow,
  }) {
    var total = Duration.zero;
    for (final entry in entries) {
      total += overlapDuration(
        entry,
        rangeStart,
        rangeEndExclusive,
        referenceNow: referenceNow,
      );
    }
    return total;
  }

  /// Formats [duration] as `HH:MM:SS` using zero-padded two-digit hours+.
  static String formatHms(Duration duration) {
    final safe = duration.isNegative ? Duration.zero : duration;
    final totalSeconds = safe.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final h = hours.toString().padLeft(2, '0');
    final m = minutes.toString().padLeft(2, '0');
    final s = seconds.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  /// Formats [duration] with full seconds precision (`Xh YYm ZZs`, e.g. `1h 01m 05s`).
  static String formatTotalHms(Duration duration) {
    final safe = duration.isNegative ? Duration.zero : duration;
    final totalSeconds = safe.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    return '${hours}h ${minutes.toString().padLeft(2, '0')}m ${seconds.toString().padLeft(2, '0')}s';
  }

  /// Formats [duration] as compact total `Xh Ym` (e.g. `118h 42m` or `0h 12m`).
  static String formatTotalHm(Duration duration) {
    final safe = duration.isNegative ? Duration.zero : duration;
    final totalMinutes = safe.inMinutes;
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
  }

  /// Formats a week window label like `Nov 30 – Dec 6, 2026`.
  static String formatWeekRange(DateTime start, DateTime endExclusive) {
    final inclusiveEnd = DateTime(
      endExclusive.year,
      endExclusive.month,
      endExclusive.day - 1,
    );
    if (start.year == inclusiveEnd.year && start.month == inclusiveEnd.month) {
      final month = DateFormat('MMM').format(start);
      return '$month ${start.day} – ${inclusiveEnd.day}, ${inclusiveEnd.year}';
    }
    if (start.year == inclusiveEnd.year) {
      final startFmt = DateFormat('MMM d').format(start);
      final endFmt = DateFormat('MMM d, y').format(inclusiveEnd);
      return '$startFmt – $endFmt';
    }
    final startFmt = DateFormat('MMM d, y').format(start);
    final endFmt = DateFormat('MMM d, y').format(inclusiveEnd);
    return '$startFmt – $endFmt';
  }

  /// Formats a month label like `December 2026`.
  static String formatMonthLabel(DateTime monthStart) =>
      DateFormat('MMMM y').format(monthStart);
}
