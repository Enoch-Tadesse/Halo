import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ta_clock/app.dart';
import 'package:ta_clock/data/database_helper.dart';
import 'package:ta_clock/data/preferences_service.dart';
import 'package:ta_clock/data/time_entry_repository.dart';
import 'package:ta_clock/services/report_generator.dart';
import 'package:ta_clock/state/time_tracker_controller.dart';

void main() {
  testWidgets(
    'Defaults to Current Month, toggles to Week, checks in, and checks out',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfiNoIsolate;

      var fakeNow = DateTime(2026, 12, 2, 9, 0, 0);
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

      await tester.pumpWidget(
        TaClockApp(
          controller: controller,
          reportGenerator: ReportGenerator(repository),
        ),
      );
      await tester.pump();

      expect(find.text('Halo'), findsOneWidget);
      expect(find.text('CURRENT MONTH'), findsOneWidget);
      expect(find.text('0h 00m 00s'), findsOneWidget);
      expect(find.text('Tap to Check In'), findsOneWidget);
      expect(
        find.text('100% offline • stored locally on device'),
        findsNothing,
      );
      expect(
        find.text('Local only — data could be lost'),
        findsNothing,
      );

      // Toggle Total Time card to Current Week.
      await tester.tap(find.text('Week'));
      await tester.pump();
      expect(find.text('CURRENT WEEK'), findsOneWidget);

      // Tap to Check In.
      await tester.tap(find.text('Tap to Check In'));
      await tester.pump();
      expect(find.text('Tap to Check Out'), findsOneWidget);
      expect(find.text('1M MILESTONE'), findsOneWidget);
      expect(find.textContaining('+ 00:00:00 active'), findsOneWidget);

      // Advance clock by 1 hour 15 minutes 12 seconds and tap Check Out.
      fakeNow = fakeNow.add(const Duration(hours: 1, minutes: 15, seconds: 12));
      await tester.tap(find.text('Tap to Check Out'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Tap to Check In'), findsOneWidget);
      expect(find.text('1h 15m 12s'), findsOneWidget);

      // Verify editing active check-in updates elapsed time immediately.
      await tester.tap(find.text('Tap to Check In'));
      await tester.pump();
      await controller.editActiveCheckIn(
        fakeNow.subtract(const Duration(minutes: 45)),
      );
      await tester.pump();
      expect(find.textContaining('+ 00:45:00 active'), findsOneWidget);

      controller.dispose();
      await dbHelper.close();
    },
  );
}
