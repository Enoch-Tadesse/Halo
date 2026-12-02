import 'package:shared_preferences/shared_preferences.dart';

import '../models/period_report.dart';

/// Persists user preferences locally on device.
class PreferencesService {
  PreferencesService(this._prefs);

  static const String _keyTotalMode = 'total_period_mode';
  static const String _keyReportFrequency = 'report_frequency';
  static const String _keyWeekStartDay = 'week_start_day';

  final SharedPreferences _prefs;

  static Future<PreferencesService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return PreferencesService(prefs);
  }

  /// Home screen Total Time view (defaults to current month).
  PeriodFrequency get totalPeriodMode {
    final raw = _prefs.getString(_keyTotalMode);
    return raw == PeriodFrequency.weekly.name
        ? PeriodFrequency.weekly
        : PeriodFrequency.monthly;
  }

  Future<void> setTotalPeriodMode(PeriodFrequency mode) async {
    await _prefs.setString(_keyTotalMode, mode.name);
  }

  /// Personal choice for report generation cadence (defaults to monthly).
  PeriodFrequency get reportFrequency {
    final raw = _prefs.getString(_keyReportFrequency);
    return raw == PeriodFrequency.weekly.name
        ? PeriodFrequency.weekly
        : PeriodFrequency.monthly;
  }

  Future<void> setReportFrequency(PeriodFrequency frequency) async {
    await _prefs.setString(_keyReportFrequency, frequency.name);
  }

  /// Configurable start of week (`DateTime.monday` or `DateTime.sunday`).
  int get weekStartDay {
    final value = _prefs.getInt(_keyWeekStartDay);
    if (value == DateTime.sunday || value == DateTime.monday) {
      return value!;
    }
    return DateTime.monday;
  }

  Future<void> setWeekStartDay(int weekday) async {
    final normalized = weekday == DateTime.sunday
        ? DateTime.sunday
        : DateTime.monday;
    await _prefs.setInt(_keyWeekStartDay, normalized);
  }
}
