import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Manages the local write-through SQLite cache for `Halo`.
class DatabaseHelper {
  DatabaseHelper({this.databasePathOverride, this.initializeFfiFactory = true});

  static const String databaseFileName = 'ta_clock.db';
  static const int _databaseVersion = 2;
  static const String tableEntries = 'time_entries';

  final String? databasePathOverride;
  final bool initializeFfiFactory;
  Database? _database;

  static bool _ffiInitialized = false;

  static void ensureInitializedForPlatform() {
    if (!kIsWeb &&
        (Platform.isLinux || Platform.isWindows || Platform.isMacOS) &&
        !_ffiInitialized) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      _ffiInitialized = true;
    }
  }

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    if (initializeFfiFactory) {
      ensureInitializedForPlatform();
    }

    final String dbPath;
    if (databasePathOverride != null) {
      dbPath = databasePathOverride!;
    } else {
      final dbDir = await getDatabasesPath();
      dbPath = p.join(dbDir, databaseFileName);
    }

    _database = await openDatabase(
      dbPath,
      version: _databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return _database!;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableEntries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sync_id TEXT NOT NULL UNIQUE,
        checked_in_at INTEGER NOT NULL,
        checked_out_at INTEGER,
        updated_at INTEGER NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await _createIndexes(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE $tableEntries ADD COLUMN sync_id TEXT');
      await db.execute(
        'ALTER TABLE $tableEntries ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        "UPDATE $tableEntries SET sync_id = 'legacy_' || id || '_' || checked_in_at WHERE sync_id IS NULL",
      );
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_sync_id ON $tableEntries(sync_id)',
      );
    }
  }

  Future<void> _createIndexes(Database db) async {
    await db.execute(
      'CREATE UNIQUE INDEX idx_sync_id ON $tableEntries(sync_id)',
    );
    await db.execute(
      'CREATE INDEX idx_checked_in_at ON $tableEntries(checked_in_at)',
    );
    await db.execute(
      'CREATE INDEX idx_checked_out_at ON $tableEntries(checked_out_at)',
    );
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
