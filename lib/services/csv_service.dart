import '../models/time_entry.dart';
import '../data/time_entry_repository.dart';

/// Outcome of parsing a CSV file for import.
class CsvParseResult {
  const CsvParseResult({required this.entries, required this.invalidRows});

  final List<TimeEntry> entries;

  /// 1-based line numbers (in the file) of rows that could not be read.
  final List<int> invalidRows;
}

/// Thrown when a file is not a usable Halo CSV at all (e.g. missing columns).
class CsvFormatException implements Exception {
  const CsvFormatException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Converts time entries to/from a spreadsheet-friendly CSV.
///
/// Columns: `entry_id, date, check_in, check_out, duration_hours, duration`.
/// `check_in` / `check_out` are ISO 8601 local times with UTC offset
/// (e.g. `2026-12-02T09:15:00+03:00`) so files round-trip exactly while still
/// being readable in Excel / Google Sheets. Only `check_in` is required on
/// import; `entry_id` is used to skip rows that already exist.
class CsvService {
  const CsvService._();

  static const List<String> header = [
    'entry_id',
    'date',
    'check_in',
    'check_out',
    'duration_hours',
    'duration',
  ];

  static const _checkInAliases = [
    'check_in',
    'checkin',
    'checked_in_at',
    'check_in_time',
    'start',
    'start_time',
  ];
  static const _checkOutAliases = [
    'check_out',
    'checkout',
    'checked_out_at',
    'check_out_time',
    'end',
    'end_time',
  ];
  static const _idAliases = ['entry_id', 'id', 'sync_id'];

  /// Builds CSV text for [entries] (deleted entries are skipped), oldest first.
  static String toCsv(List<TimeEntry> entries) {
    final rows = entries.where((e) => !e.isDeleted).toList()
      ..sort((a, b) => a.checkedInAt.compareTo(b.checkedInAt));

    final buffer = StringBuffer()..write('${header.join(',')}\r\n');
    for (final e in rows) {
      final inLocal = e.checkedInAt.toLocal();
      final outLocal = e.checkedOutAt?.toLocal();
      final elapsed = outLocal == null
          ? null
          : outLocal.difference(inLocal).isNegative
          ? Duration.zero
          : outLocal.difference(inLocal);
      final fields = [
        e.syncId,
        _date(inLocal),
        _isoWithOffset(inLocal),
        outLocal == null ? '' : _isoWithOffset(outLocal),
        elapsed == null ? '' : (elapsed.inSeconds / 3600).toStringAsFixed(2),
        elapsed == null ? '' : _hms(elapsed),
      ];
      buffer.write('${fields.map(_escape).join(',')}\r\n');
    }
    return buffer.toString();
  }

  /// Parses CSV text exported by Halo (or a hand-made sheet with at least a
  /// check-in column) into entries ready for import.
  static CsvParseResult parse(String content) {
    final rows = _splitRows(content);
    // Drop fully empty lines but remember original line numbers.
    final indexed = <(int, List<String>)>[];
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row.every((cell) => cell.trim().isEmpty)) continue;
      indexed.add((i + 1, row));
    }
    if (indexed.isEmpty) {
      throw const CsvFormatException('The file is empty.');
    }

    final headerRow = indexed.first.$2
        .map((h) => h.trim().toLowerCase())
        .toList();
    int find(List<String> aliases) {
      for (final alias in aliases) {
        final idx = headerRow.indexOf(alias);
        if (idx != -1) return idx;
      }
      return -1;
    }

    final inIdx = find(_checkInAliases);
    final outIdx = find(_checkOutAliases);
    final idIdx = find(_idAliases);
    if (inIdx == -1) {
      throw const CsvFormatException(
        'No "check_in" column found. Use a CSV exported from Halo.',
      );
    }

    final entries = <TimeEntry>[];
    final invalid = <int>[];
    final now = DateTime.now();

    for (final (lineNo, row) in indexed.skip(1)) {
      String cell(int idx) =>
          idx >= 0 && idx < row.length ? row[idx].trim() : '';

      final checkIn = _parseDate(cell(inIdx));
      final outRaw = cell(outIdx);
      final checkOut = outRaw.isEmpty ? null : _parseDate(outRaw);
      if (checkIn == null ||
          (outRaw.isNotEmpty && checkOut == null) ||
          (checkOut != null && checkOut.isBefore(checkIn)) ||
          checkIn.isAfter(now)) {
        invalid.add(lineNo);
        continue;
      }

      final id = cell(idIdx);
      entries.add(
        TimeEntry(
          syncId: id.isNotEmpty
              ? id
              : TimeEntryRepository.generateSyncId(checkIn),
          checkedInAt: checkIn,
          checkedOutAt: checkOut,
          updatedAt: now,
        ),
      );
    }

    return CsvParseResult(entries: entries, invalidRows: invalid);
  }

  // ---------------------------------------------------------------- helpers

  static String _two(int v) => v.toString().padLeft(2, '0');

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

  static String _isoWithOffset(DateTime local) {
    final offset = local.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final abs = offset.abs();
    return '${_date(local)}T${_two(local.hour)}:${_two(local.minute)}:'
        '${_two(local.second)}$sign${_two(abs.inHours)}:'
        '${_two(abs.inMinutes.remainder(60))}';
  }

  static String _hms(Duration d) =>
      '${_two(d.inHours)}:${_two(d.inMinutes.remainder(60))}:'
      '${_two(d.inSeconds.remainder(60))}';

  static String _escape(String value) {
    if (value.contains(RegExp(r'[",\r\n]'))) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  static DateTime? _parseDate(String raw) {
    if (raw.isEmpty) return null;
    // Accept "2026-12-02 09:15" (space instead of T) as spreadsheets often
    // reformat it that way.
    final normalized = raw.contains('T') ? raw : raw.replaceFirst(' ', 'T');
    final parsed = DateTime.tryParse(normalized);
    return parsed?.toLocal();
  }

  /// Minimal RFC 4180 reader: quoted fields, escaped quotes, CRLF/LF, BOM.
  static List<List<String>> _splitRows(String input) {
    final text = input.startsWith('﻿') ? input.substring(1) : input;
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          field.write(ch);
        }
        continue;
      }
      switch (ch) {
        case '"':
          inQuotes = true;
        case ',':
          row.add(field.toString());
          field.clear();
        case '\r':
          break;
        case '\n':
          row.add(field.toString());
          field.clear();
          rows.add(row);
          row = <String>[];
        default:
          field.write(ch);
      }
    }
    if (field.isNotEmpty || row.isNotEmpty) {
      row.add(field.toString());
      rows.add(row);
    }
    return rows;
  }
}
