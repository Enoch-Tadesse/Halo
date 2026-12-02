import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ta_clock/data/database_helper.dart';
import 'package:ta_clock/data/time_entry_repository.dart';
import 'package:ta_clock/services/csv_service.dart';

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

  tearDown(() async => dbHelper.close());

  test('export -> parse round-trips timestamps exactly', () async {
    final a = await repository.checkIn(DateTime(2026, 11, 3, 9, 0, 0));
    await repository.checkOut(a.id!, DateTime(2026, 11, 3, 17, 30, 15));
    await repository.checkIn(DateTime(2026, 11, 4, 8, 45));

    final csv = CsvService.toCsv(await repository.getAllEntries());
    final lines = csv.trim().split('\r\n');
    expect(lines.first, CsvService.header.join(','));
    expect(lines, hasLength(3));
    expect(lines[1], contains('8.50'));
    expect(lines[1], contains('08:30:15'));

    final parsed = CsvService.parse(csv);
    expect(parsed.invalidRows, isEmpty);
    expect(parsed.entries, hasLength(2));
    expect(parsed.entries.first.checkedInAt, DateTime(2026, 11, 3, 9, 0, 0));
    expect(parsed.entries.first.checkedOutAt, DateTime(2026, 11, 3, 17, 30, 15));
    expect(parsed.entries.last.checkedOutAt, isNull);
    expect(parsed.entries.first.syncId, a.syncId);
  });

  test('re-importing an export skips everything as duplicates', () async {
    final a = await repository.checkIn(DateTime(2026, 11, 3, 9));
    await repository.checkOut(a.id!, DateTime(2026, 11, 3, 12));
    final csv = CsvService.toCsv(await repository.getAllEntries());

    final summary =
        await repository.importEntries(CsvService.parse(csv).entries);
    expect(summary.imported, 0);
    expect(summary.skipped, 1);
    expect(await repository.getAllEntries(), hasLength(1));
  });

  test('imports a hand-made sheet into an empty database', () async {
    const csv = '﻿Check_In,Check_Out,notes\n'
        '2026-10-01 09:00,2026-10-01 17:00,"office, day 1"\n'
        '2026-10-02 09:00,2026-10-02 08:00,backwards\n'
        'garbage,,x\n'
        '\n';
    final parsed = CsvService.parse(csv);
    expect(parsed.entries, hasLength(1));
    expect(parsed.invalidRows, [3, 4]);

    final summary = await repository.importEntries(parsed.entries);
    expect(summary.imported, 1);
    final all = await repository.getAllEntries();
    expect(all.single.checkedOutAt, DateTime(2026, 10, 1, 17));
  });

  test('restores a deleted entry and refuses a second running session',
      () async {
    final a = await repository.checkIn(DateTime(2026, 11, 3, 9));
    await repository.checkOut(a.id!, DateTime(2026, 11, 3, 12));
    final csv = CsvService.toCsv(await repository.getAllEntries());
    await repository.deleteEntry(a.id!);
    await repository.checkIn(DateTime(2026, 11, 5, 9));

    final open = CsvService.parse(
      'check_in,check_out\n2026-11-04T09:00:00,\n',
    ).entries;
    final summary = await repository.importEntries([
      ...CsvService.parse(csv).entries,
      ...open,
    ]);
    expect(summary.imported, 1);
    expect(summary.skipped, 1);
    expect(await repository.getAllEntries(), hasLength(2));
  });

  test('rejects files without a check-in column', () {
    expect(
      () => CsvService.parse('foo,bar\n1,2\n'),
      throwsA(isA<CsvFormatException>()),
    );
  });
}
