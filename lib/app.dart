import 'package:material_ui/material_ui.dart';

import 'services/pdf_export_service.dart';
import 'services/report_generator.dart';
import 'state/time_tracker_controller.dart';
import 'ui/screens/home_screen.dart';
import 'ui/theme/app_theme.dart';

/// Root MaterialApp widget for `ta_clock`.
class TaClockApp extends StatelessWidget {
  const TaClockApp({
    super.key,
    required this.controller,
    required this.reportGenerator,
    this.pdfExportService = const PdfExportService(),
  });

  final TimeTrackerController controller;
  final ReportGenerator reportGenerator;
  final PdfExportService pdfExportService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Halo',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.dark,
      home: HomeScreen(
        controller: controller,
        reportGenerator: reportGenerator,
        pdfExportService: pdfExportService,
      ),
    );
  }
}
