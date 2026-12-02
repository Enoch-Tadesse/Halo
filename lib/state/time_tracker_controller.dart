import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/preferences_service.dart';
import '../data/time_entry_repository.dart';
import '../models/period_report.dart';
import '../models/time_entry.dart';
import '../services/csv_service.dart';
import '../services/duration_calculator.dart';

/// Coordinates local SQLite storage, live timer ticks, saved totals,
/// persistent preferences, and CSV export/import.
class TimeTrackerController extends ChangeNotifier {
  TimeTrackerController({
    required this.repository,
    required this.preferences,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final TimeEntryRepository repository;
  final PreferencesService preferences;
  final DateTime Function() _clock;

  Timer? _ticker;
  bool _initialized = false;
  bool _busy = false;

  TimeEntry? _activeEntry;
  TimeEntry? _lastCompletedEntry;
  Duration _monthSavedTotal = Duration.zero;
  Duration _weekSavedTotal = Duration.zero;

  PeriodFrequency _totalMode = PeriodFrequency.monthly;
  PeriodFrequency _reportFrequency = PeriodFrequency.monthly;
  int _weekStartDay = DateTime.monday;

  bool get isInitialized => _initialized;
  bool get isBusy => _busy;
  bool get isCheckedIn => _activeEntry != null;
  TimeEntry? get activeEntry => _activeEntry;
  TimeEntry? get lastCompletedEntry => _lastCompletedEntry;

  PeriodFrequency get totalMode => _totalMode;
  PeriodFrequency get reportFrequency => _reportFrequency;
  int get weekStartDay => _weekStartDay;

  Duration get monthSavedTotal => _monthSavedTotal;
  Duration get weekSavedTotal => _weekSavedTotal;

  Duration get activeSavedTotal => _totalMode == PeriodFrequency.monthly
      ? _monthSavedTotal
      : _weekSavedTotal;

  Duration get currentSessionElapsed {
    final entry = _activeEntry;
    if (entry == null) return Duration.zero;
    return entry.elapsedAt(_clock());
  }

  DateTime get now => _clock();

  Future<void> initialize() async {
    _loadPrefsIntoFields();
    await refresh();
    _initialized = true;
    notifyListeners();
  }

  void _loadPrefsIntoFields() {
    _totalMode = preferences.totalPeriodMode;
    _reportFrequency = preferences.reportFrequency;
    _weekStartDay = preferences.weekStartDay;
  }

  /// Reloads active session, last completed session, and saved period totals.
  Future<void> refresh() async {
    _activeEntry = await repository.getActiveEntry();
    _lastCompletedEntry = await repository.getLastCompletedEntry();
    await _recomputeSavedTotals();
    _syncTicker();
    notifyListeners();
  }

  Future<void> _recomputeSavedTotals() async {
    final currentNow = _clock();

    final monthStart = DurationCalculator.startOfMonth(currentNow);
    final monthEnd = DurationCalculator.endOfMonthExclusive(currentNow);
    final monthEntries = await repository.getEntriesOverlappingRange(
      monthStart,
      monthEnd,
      completedOnly: true,
    );
    _monthSavedTotal = DurationCalculator.sumOverlap(
      monthEntries,
      monthStart,
      monthEnd,
    );

    final weekStart = DurationCalculator.startOfWeek(currentNow, _weekStartDay);
    final weekEnd = DurationCalculator.endOfWeekExclusive(
      currentNow,
      _weekStartDay,
    );
    final weekEntries = await repository.getEntriesOverlappingRange(
      weekStart,
      weekEnd,
      completedOnly: true,
    );
    _weekSavedTotal = DurationCalculator.sumOverlap(
      weekEntries,
      weekStart,
      weekEnd,
    );
  }

  void _syncTicker() {
    if (_activeEntry != null) {
      _ticker ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => notifyListeners(),
      );
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  Future<void> toggleCheckInOut() async {
    if (_busy) return;
    _busy = true;
    notifyListeners();

    try {
      final currentNow = _clock();
      final active = _activeEntry;
      if (active == null) {
        _activeEntry = await repository.checkIn(currentNow);
      } else {
        final completed = await repository.checkOut(active.id!, currentNow);
        _activeEntry = null;
        _lastCompletedEntry = completed;
        await _recomputeSavedTotals();
      }
      _syncTicker();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> editActiveCheckIn(DateTime newCheckIn) async {
    final active = _activeEntry;
    if (active == null || active.id == null) return;

    _activeEntry = await repository.updateCheckInTime(
      active.id!,
      newCheckIn,
      referenceNow: _clock(),
    );
    notifyListeners();
  }

  Future<void> updateSavedEntry(TimeEntry updated) async {
    await repository.updateEntry(updated, referenceNow: _clock());
    await refresh();
  }

  Future<void> deleteSavedEntry(int id) async {
    await repository.deleteEntry(id);
    await refresh();
  }

  Future<void> setTotalMode(PeriodFrequency mode) async {
    if (_totalMode == mode) return;
    _totalMode = mode;
    await preferences.setTotalPeriodMode(mode);
    notifyListeners();
  }

  Future<void> setReportFrequency(PeriodFrequency frequency) async {
    if (_reportFrequency == frequency) return;
    _reportFrequency = frequency;
    await preferences.setReportFrequency(frequency);
    notifyListeners();
  }

  Future<void> setWeekStartDay(int weekday) async {
    final normalized = weekday == DateTime.sunday
        ? DateTime.sunday
        : DateTime.monday;
    if (_weekStartDay == normalized) return;
    _weekStartDay = normalized;
    await preferences.setWeekStartDay(normalized);
    await _recomputeSavedTotals();
    notifyListeners();
  }

  /// Builds a CSV of every saved session (including a running one).
  Future<String> exportCsv() async {
    final entries = await repository.getAllEntries();
    return CsvService.toCsv(entries);
  }

  /// Parses [content] and adds sessions that don't already exist.
  /// Throws [CsvFormatException] when the file isn't a usable CSV.
  Future<CsvImportResult> importCsv(String content) async {
    final parsed = CsvService.parse(content);
    final summary = await repository.importEntries(parsed.entries);
    await refresh();
    return CsvImportResult(
      imported: summary.imported,
      skipped: summary.skipped,
      invalid: parsed.invalidRows.length,
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}

/// Counts shown to the user after a CSV import.
class CsvImportResult {
  const CsvImportResult({
    required this.imported,
    required this.skipped,
    required this.invalid,
  });

  final int imported;

  /// Rows that already existed (or a second running session).
  final int skipped;

  /// Rows with unreadable or impossible times.
  final int invalid;
}
