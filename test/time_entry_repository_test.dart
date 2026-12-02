import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ta_clock/data/database_helper.dart';
import 'package:ta_clock/data/time_entry_repository.dart';

void main() {
  late DatabaseHelper dbHelper;
  late TimeEntryRepository repository;

  setUp(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    dbHelper = DatabaseHelper(
      databasePathOverride: inMemoryDatabasePath,
      initializeFfiFactory: false,
    );
    repository = TimeEntryRepository(dbHelper);
  });

  tearDown(() async {
    await dbHelper.close();
  });

  test('checkIn creates open entry and prevents duplicate open sessions',
      () async {
    final t1 = DateTime(2026, 12, 2, 9, 0);
    final t2 = DateTime(2026, 12, 2, 9, 5);

    final first = await repository.checkIn(t1);
    final second = await repository.checkIn(t2);

    expect(first.id, isNotNull);
    expect(first.isActive, isTrue);
    expect(second.id, first.id);
    expect(second.checkedInAt, t1);
  });

  test('updateCheckInTime updates active check-in and validates bounds',
      () async {
    final start = DateTime(2026, 12, 2, 10, 0);
    final entry = await repository.checkIn(start);

    final earlier = DateTime(2026, 12, 2, 8, 45);
    final updated = await repository.updateCheckInTime(
      entry.id!,
      earlier,
      referenceNow: DateTime(2026, 12, 2, 10, 30),
    );
    expect(updated.checkedInAt, earlier);

    expect(
      () => repository.updateCheckInTime(
        entry.id!,
        DateTime(2026, 12, 2, 11, 0),
        referenceNow: DateTime(2026, 12, 2, 10, 30),
      ),
      throwsArgumentError,
    );
  });

  test('checkOut closes entry and getEntriesOverlappingRange returns it',
      () async {
    final start = DateTime(2026, 12, 2, 9, 0);
    final end = DateTime(2026, 12, 2, 11, 30);
    final active = await repository.checkIn(start);
    final closed = await repository.checkOut(active.id!, end);

    expect(closed.isActive, isFalse);
    expect(closed.checkedOutAt, end);
    expect(await repository.getActiveEntry(), isNull);

    final rangeEntries = await repository.getEntriesOverlappingRange(
      DateTime(2026, 12, 2),
      DateTime(2026, 12, 3),
    );
    expect(rangeEntries.length, 1);
    expect(rangeEntries.first.id, closed.id);
  });
}
