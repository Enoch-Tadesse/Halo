import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'data/database_helper.dart';
import 'data/preferences_service.dart';
import 'data/time_entry_repository.dart';
import 'services/report_generator.dart';
import 'state/time_tracker_controller.dart';
import 'ui/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppTheme.background,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final dbHelper = DatabaseHelper();
  final repository = TimeEntryRepository(dbHelper);
  final preferences = await PreferencesService.create();
  final controller = TimeTrackerController(
    repository: repository,
    preferences: preferences,
  );
  await controller.initialize();

  final reportGenerator = ReportGenerator(repository);

  runApp(TaClockApp(controller: controller, reportGenerator: reportGenerator));
}
