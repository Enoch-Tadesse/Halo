import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ta_clock/app.dart';
import 'package:ta_clock/data/database_helper.dart';
import 'package:ta_clock/data/preferences_service.dart';
import 'package:ta_clock/data/time_entry_repository.dart';
import 'package:ta_clock/models/period_report.dart';
import 'package:ta_clock/models/time_entry.dart';
import 'package:ta_clock/services/duration_calculator.dart';
import 'package:ta_clock/services/report_generator.dart';
import 'package:ta_clock/state/time_tracker_controller.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  test('Controller persists active check-in & preferences across app restart',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('ta_clock_restart_');
    final dbPath = p.join(tempDir.path, 'ta_clock.db');
    SharedPreferences.setMockInitialValues({});

    final tCheckIn = DateTime(2026, 12, 2, 8, 30);
    var fakeNow = tCheckIn;

    // Session 1: check in and toggle preferences.
    final db1 = DatabaseHelper(
      databasePathOverride: dbPath,
      initializeFfiFactory: false,
    );
    final repo1 = TimeEntryRepository(db1);
    final prefs1 = await PreferencesService.create();
    final ctrl1 = TimeTrackerController(
      repository: repo1,
      preferences: prefs1,
      clock: () => fakeNow,
    );
    await ctrl1.initialize();
    await ctrl1.setTotalMode(PeriodFrequency.weekly);
    await ctrl1.setWeekStartDay(DateTime.sunday);
    await ctrl1.toggleCheckInOut();
    expect(ctrl1.isCheckedIn, isTrue);
    ctrl1.dispose();
    await db1.close();

    // Session 2: reopen from scratch 45 minutes later.
    fakeNow = tCheckIn.add(const Duration(minutes: 45));
    final db2 = DatabaseHelper(
      databasePathOverride: dbPath,
      initializeFfiFactory: false,
    );
    final repo2 = TimeEntryRepository(db2);
    final prefs2 = await PreferencesService.create();
    final ctrl2 = TimeTrackerController(
      repository: repo2,
      preferences: prefs2,
      clock: () => fakeNow,
    );
    await ctrl2.initialize();

    expect(ctrl2.isCheckedIn, isTrue);
    expect(ctrl2.activeEntry?.checkedInAt, tCheckIn);
    expect(ctrl2.currentSessionElapsed, const Duration(minutes: 45));
    expect(ctrl2.totalMode, PeriodFrequency.weekly);
    expect(ctrl2.weekStartDay, DateTime.sunday);

    ctrl2.dispose();
    await db2.close();
    await tempDir.delete(recursive: true);
  });

  test('Cross-year midnight session splits accurately between Dec and Jan', () {
    final entry = TimeEntry(
      id: 10,
      syncId: 'sync_cross_year',
      checkedInAt: DateTime(2026, 12, 31, 23, 0),
      checkedOutAt: DateTime(2027, 1, 1, 2, 0),
      updatedAt: DateTime(2027, 1, 1, 2, 0),
    );

    final decStart = DurationCalculator.startOfMonth(DateTime(2026, 12, 1));
    final decEnd =
        DurationCalculator.endOfMonthExclusive(DateTime(2026, 12, 1));
    final janStart = DurationCalculator.startOfMonth(DateTime(2027, 1, 1));
    final janEnd = DurationCalculator.endOfMonthExclusive(DateTime(2027, 1, 1));

    expect(
      DurationCalculator.overlapDuration(entry, decStart, decEnd),
      const Duration(hours: 1),
    );
    expect(
      DurationCalculator.overlapDuration(entry, janStart, janEnd),
      const Duration(hours: 2),
    );
  });

  test('Repository updateEntry validates future/inverted times and deletes cleanly',
      () async {
    final dbHelper = DatabaseHelper(
      databasePathOverride: inMemoryDatabasePath,
      initializeFfiFactory: false,
    );
    final repo = TimeEntryRepository(dbHelper);
    final refNow = DateTime(2026, 12, 2, 15, 0);

    final open = await repo.checkIn(DateTime(2026, 12, 2, 9, 0));
    final closed = await repo.checkOut(open.id!, DateTime(2026, 12, 2, 11, 0));

    // Reject inverted check-in > check-out.
    expect(
      () => repo.updateEntry(
        closed.copyWith(checkedInAt: DateTime(2026, 12, 2, 12, 0)),
        referenceNow: refNow,
      ),
      throwsArgumentError,
    );

    // Reject future check-out.
    expect(
      () => repo.updateEntry(
        closed.copyWith(checkedOutAt: DateTime(2026, 12, 2, 16, 0)),
        referenceNow: refNow,
      ),
      throwsArgumentError,
    );

    // Valid edit + delete.
    final updated = await repo.updateEntry(
      closed.copyWith(checkedOutAt: DateTime(2026, 12, 2, 12, 30)),
      referenceNow: refNow,
    );
    expect(updated.elapsedAt(refNow), const Duration(hours: 3, minutes: 30));

    await repo.deleteEntry(updated.id!);
    final remaining = await repo.getEntriesOverlappingRange(
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 31),
    );
    expect(remaining, isEmpty);
    await dbHelper.close();
  });

  testWidgets(
      'Edit check-in sheet + Report screen Weekly/Monthly & Week-Start config flow',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    SharedPreferences.setMockInitialValues({});
    var fakeNow = DateTime(2026, 12, 2, 12, 0, 0);
    final dbHelper = DatabaseHelper(
      databasePathOverride: inMemoryDatabasePath,
      initializeFfiFactory: false,
    );
    final repository = TimeEntryRepository(dbHelper);
    final preferences = await PreferencesService.create();
    final controller = TimeTrackerController(
      repository: repository,
      preferences: preferences,
      clock: () => fakeNow,
    );
    await controller.initialize();
    final e = await repository.checkIn(DateTime(2026, 12, 2, 9, 0));
    await repository.checkOut(e.id!, DateTime(2026, 12, 2, 11, 0));
    await controller.refresh();

    await tester.pumpWidget(
      TaClockApp(
        controller: controller,
        reportGenerator: ReportGenerator(repository),
      ),
    );
    await tester.pump();

    // Verify saved total shows 2h 00m 00s.
    expect(find.text('2h 00m 00s'), findsOneWidget);

    // Open active check-in, open edit sheet, nudge -30m, save.
    await tester.tap(find.text('Tap to Check In'));
    await tester.pump();
    await tester.tap(find.textContaining('Checked in Today'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Edit Check-In Time'), findsOneWidget);
    await tester.tap(find.text('-30m'));
    await tester.pump();
    await tester.tap(find.text('Save Changes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.textContaining('+ 00:30:00 active'), findsOneWidget);

    // Navigate to Reports screen.
    await tester.tap(find.text('Reports'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Monthly'), findsOneWidget);
    expect(find.text('Weekly'), findsOneWidget);
    expect(find.text('Week: Mon'), findsOneWidget);
    expect(find.text('02:00:00'), findsOneWidget);

    // Switch to Weekly & toggle Week Start Day to Sunday.
    await tester.tap(find.text('Weekly'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Week: Mon'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Week: Sun'), findsOneWidget);

    // Verify no layout errors in small viewport too.
    await tester.binding.setSurfaceSize(const Size(360, 640));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.binding.setSurfaceSize(null);

    controller.dispose();
    await dbHelper.close();
  });
}
