import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ta_clock/models/period_report.dart';
import 'package:ta_clock/models/time_entry.dart';
import 'package:ta_clock/services/pdf_export_service.dart';
import 'package:ta_clock/services/report_generator.dart';

void main() {
  test('PdfExportService builds valid PDF bytes for weekly report', () async {
    final report = ReportGenerator.buildFromEntries(
      frequency: PeriodFrequency.weekly,
      rangeStart: DateTime(2026, 11, 30),
      rangeEndExclusive: DateTime(2026, 12, 7),
      entries: [
        TimeEntry(
          id: 1,
          syncId: 'sync_pdf_1',
          checkedInAt: DateTime(2026, 12, 1, 9, 0),
          checkedOutAt: DateTime(2026, 12, 1, 11, 15),
          updatedAt: DateTime(2026, 12, 1, 11, 15),
        ),
      ],
    );

    const service = PdfExportService();
    final bytes = await service.buildPdfBytes(
      report,
      now: DateTime(2026, 12, 2, 10, 0),
    );

    expect(bytes.length, greaterThan(500));
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
  });
}
