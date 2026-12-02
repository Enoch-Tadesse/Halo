import 'dart:math' as math;

import '../models/time_entry.dart';
import 'database_helper.dart';

/// Result of [TimeEntryRepository.importEntries].
class ImportSummary {
  const ImportSummary({required this.imported, required this.skipped});
  final int imported;
  final int skipped;
}

/// Repository handling CRUD, date-range queries, and CSV import for local
/// [TimeEntry] records.
class TimeEntryRepository {
  TimeEntryRepository(this._dbHelper);

  final DatabaseHelper _dbHelper;
  static final math.Random _random = math.Random.secure();

  static String generateSyncId(DateTime at) {
    final suffix = _random.nextInt(1 << 30).toRadixString(36);
    return '${at.toUtc().microsecondsSinceEpoch}_$suffix';
  }

  /// Returns the currently active (unclosed, non-deleted) session, if any.
  Future<TimeEntry?> getActiveEntry() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseHelper.tableEntries,
      where: 'checked_out_at IS NULL AND is_deleted = 0',
      orderBy: 'checked_in_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return TimeEntry.fromMap(rows.first);
  }

  /// Returns the most recently completed non-deleted session, if any.
  Future<TimeEntry?> getLastCompletedEntry() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseHelper.tableEntries,
      where: 'checked_out_at IS NOT NULL AND is_deleted = 0',
      orderBy: 'checked_out_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return TimeEntry.fromMap(rows.first);
  }

  /// Returns all non-deleted entries, newest first (used for CSV export).
  Future<List<TimeEntry>> getAllEntries() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseHelper.tableEntries,
      where: 'is_deleted = 0',
      orderBy: 'checked_in_at DESC',
    );
    return rows.map(TimeEntry.fromMap).toList();
  }

  /// Imports [entries] (e.g. from CSV) without touching existing data.
  ///
  /// A row is skipped as a duplicate when an entry with the same id or the
  /// same check-in second already exists. An open (not checked-out) row is
  /// only imported when no session is currently running, since only one
  /// session can be active at a time. Previously deleted entries with a
  /// matching id are restored.
  Future<ImportSummary> importEntries(List<TimeEntry> entries) async {
    final db = await _dbHelper.database;
    var imported = 0;
    var skipped = 0;

    await db.transaction((txn) async {
      final activeRows = await txn.query(
        DatabaseHelper.tableEntries,
        columns: ['id'],
        where: 'checked_out_at IS NULL AND is_deleted = 0',
        limit: 1,
      );
      var hasActive = activeRows.isNotEmpty;

      for (final entry in entries) {
        final checkInSec =
            entry.checkedInAt.toUtc().millisecondsSinceEpoch ~/ 1000;
        final existing = await txn.query(
          DatabaseHelper.tableEntries,
          columns: ['id', 'is_deleted', 'sync_id'],
          where: 'sync_id = ? OR (is_deleted = 0 AND checked_in_at / 1000 = ?)',
          whereArgs: [entry.syncId, checkInSec],
        );
        final live = existing.where((r) => r['is_deleted'] == 0);
        if (live.isNotEmpty) {
          skipped++;
          continue;
        }
        if (entry.checkedOutAt == null) {
          if (hasActive) {
            skipped++;
            continue;
          }
          hasActive = true;
        }

        final map = entry.copyWith(id: null, isDeleted: false).toMap();
        final tombstone = existing
            .where((r) => r['sync_id'] == entry.syncId)
            .isNotEmpty;
        if (tombstone) {
          await txn.update(
            DatabaseHelper.tableEntries,
            map,
            where: 'sync_id = ?',
            whereArgs: [entry.syncId],
          );
        } else {
          await txn.insert(DatabaseHelper.tableEntries, map);
        }
        imported++;
      }
    });

    return ImportSummary(imported: imported, skipped: skipped);
  }

  /// Records a new check-in at [at], reusing any existing open session.
  Future<TimeEntry> checkIn(DateTime at) async {
    final existing = await getActiveEntry();
    if (existing != null) return existing;

    final db = await _dbHelper.database;
    final now = DateTime.now();
    final entry = TimeEntry(
      syncId: generateSyncId(at),
      checkedInAt: at,
      updatedAt: now,
    );
    final id = await db.insert(DatabaseHelper.tableEntries, entry.toMap());
    return entry.copyWith(id: id);
  }

  /// Updates the check-in timestamp of an existing entry (active or completed).
  Future<TimeEntry> updateCheckInTime(
    int id,
    DateTime newCheckIn, {
    DateTime? referenceNow,
  }) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseHelper.tableEntries,
      where: 'id = ? AND is_deleted = 0',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw StateError('TimeEntry $id not found.');
    }

    final current = TimeEntry.fromMap(rows.first);
    final upperBound = current.checkedOutAt ?? (referenceNow ?? DateTime.now());
    if (newCheckIn.isAfter(upperBound)) {
      throw ArgumentError(
        current.isActive
            ? 'Check-in time cannot be in the future.'
            : 'Check-in time must be before check-out time.',
      );
    }

    final updated = current.copyWith(
      checkedInAt: newCheckIn,
      updatedAt: DateTime.now(),
    );
    await db.update(
      DatabaseHelper.tableEntries,
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [id],
    );
    return updated;
  }

  /// Closes the active session with [at] as the check-out timestamp.
  Future<TimeEntry> checkOut(int id, DateTime at) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      DatabaseHelper.tableEntries,
      where: 'id = ? AND is_deleted = 0',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw StateError('TimeEntry $id not found.');
    }

    final current = TimeEntry.fromMap(rows.first);
    if (at.isBefore(current.checkedInAt)) {
      throw ArgumentError('Check-out time cannot be before check-in time.');
    }

    final updated = current.copyWith(
      checkedOutAt: at,
      updatedAt: DateTime.now(),
    );
    await db.update(
      DatabaseHelper.tableEntries,
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [id],
    );
    return updated;
  }

  /// Updates both timestamps of a saved entry (e.g. from report history).
  Future<TimeEntry> updateEntry(
    TimeEntry entry, {
    DateTime? referenceNow,
  }) async {
    if (entry.id == null) {
      throw ArgumentError('Cannot update a TimeEntry without an id.');
    }
    final upperBound = entry.checkedOutAt ?? (referenceNow ?? DateTime.now());
    if (entry.checkedInAt.isAfter(upperBound)) {
      throw ArgumentError('Check-in time must not exceed check-out time.');
    }
    if (entry.checkedOutAt != null &&
        entry.checkedOutAt!.isAfter(referenceNow ?? DateTime.now())) {
      throw ArgumentError('Check-out time cannot be in the future.');
    }

    final db = await _dbHelper.database;
    final updated = entry.copyWith(updatedAt: DateTime.now());
    await db.update(
      DatabaseHelper.tableEntries,
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [updated.id],
    );
    return updated;
  }

  /// Soft-deletes a saved entry by [id].
  Future<void> deleteEntry(int id) async {
    final db = await _dbHelper.database;
    await db.update(
      DatabaseHelper.tableEntries,
      {
        'is_deleted': 1,
        'updated_at': DateTime.now().toUtc().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Fetches non-deleted entries overlapping `[rangeStart, rangeEndExclusive)`.
  Future<List<TimeEntry>> getEntriesOverlappingRange(
    DateTime rangeStart,
    DateTime rangeEndExclusive, {
    bool completedOnly = true,
  }) async {
    final db = await _dbHelper.database;
    final startMs = rangeStart.toUtc().millisecondsSinceEpoch;
    final endMs = rangeEndExclusive.toUtc().millisecondsSinceEpoch;

    final whereClause = completedOnly
        ? 'is_deleted = 0 AND checked_out_at IS NOT NULL AND checked_in_at < ? AND checked_out_at > ?'
        : 'is_deleted = 0 AND checked_in_at < ? AND (checked_out_at IS NULL OR checked_out_at > ?)';

    final rows = await db.query(
      DatabaseHelper.tableEntries,
      where: whereClause,
      whereArgs: [endMs, startMs],
      orderBy: 'checked_in_at DESC',
    );
    return rows.map(TimeEntry.fromMap).toList();
  }
}
