import 'dart:io';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/period_report.dart';
import 'duration_calculator.dart';

/// Generates and exports offline PDF reports from a [PeriodReport].
class PdfExportService {
  const PdfExportService();

  /// Renders a minimal, clean PDF document and returns its raw bytes.
  Future<Uint8List> buildPdfBytes(PeriodReport report, {DateTime? now}) async {
    final doc = pw.Document(title: 'Halo Time Report', creator: 'Halo');

    final periodTitle =
        (report.frequency == PeriodFrequency.weekly
                ? DurationCalculator.formatWeekRange(
                    report.rangeStart,
                    report.rangeEndExclusive,
                  )
                : DurationCalculator.formatMonthLabel(report.rangeStart))
            .replaceAll('–', '-');

    final frequencyLabel = report.frequency == PeriodFrequency.weekly
        ? 'Weekly Report'
        : 'Monthly Report';

    final generatedAt = DateFormat('MMM d, y | h:mm a')
        .format(now ?? DateTime.now());
    final dateFmt = DateFormat('EEE, MMM d');
    final timeFmt = DateFormat('h:mm a');

    final accentColor = PdfColor.fromHex('#0D9488');
    final darkInk = PdfColor.fromHex('#0F172A');
    final mutedInk = PdfColor.fromHex('#64748B');
    final borderColor = PdfColor.fromHex('#E2E8F0');
    final cardBg = PdfColor.fromHex('#F8FAFC');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Halo',
                    style: pw.TextStyle(
                      fontSize: 22,
                      fontWeight: pw.FontWeight.bold,
                      color: darkInk,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    '$frequencyLabel  |  $periodTitle',
                    style: pw.TextStyle(
                      fontSize: 12,
                      color: accentColor,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              pw.Text(
                'Generated $generatedAt',
                style: pw.TextStyle(fontSize: 9, color: mutedInk),
              ),
            ],
          ),
          pw.SizedBox(height: 18),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: cardBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: borderColor),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _metricCell(
                  'Total Time',
                  DurationCalculator.formatTotalHms(report.totalDuration),
                  darkInk,
                  mutedInk,
                ),
                _metricCell(
                  'Sessions',
                  '${report.sessionCount}',
                  darkInk,
                  mutedInk,
                ),
                _metricCell(
                  'Active Days',
                  '${report.activeDaysCount}',
                  darkInk,
                  mutedInk,
                ),
                _metricCell(
                  'Avg / Active Day',
                  DurationCalculator.formatTotalHms(report.averagePerActiveDay),
                  darkInk,
                  mutedInk,
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 22),
          pw.Text(
            'Session Log',
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: darkInk,
            ),
          ),
          pw.SizedBox(height: 8),
          if (report.entries.isEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 20),
              child: pw.Text(
                'No completed sessions recorded in this period.',
                style: pw.TextStyle(fontSize: 11, color: mutedInk),
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.symmetric(
                inside: pw.BorderSide(color: borderColor, width: 0.6),
                outside: pw.BorderSide(color: borderColor, width: 0.8),
              ),
              headerStyle: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: darkInk,
              ),
              headerDecoration: pw.BoxDecoration(color: cardBg),
              cellStyle: pw.TextStyle(fontSize: 10, color: darkInk),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 7,
              ),
              headers: const ['Date', 'Check In', 'Check Out', 'Duration'],
              data: report.entries.map((entry) {
                final out = entry.checkedOutAt;
                final periodDuration = DurationCalculator.overlapDuration(
                  entry,
                  report.rangeStart,
                  report.rangeEndExclusive,
                );
                return [
                  dateFmt.format(entry.checkedInAt),
                  timeFmt.format(entry.checkedInAt),
                  out == null ? 'Active' : timeFmt.format(out),
                  DurationCalculator.formatHms(periodDuration),
                ];
              }).toList(),
            ),
        ],
      ),
    );

    return doc.save();
  }

  pw.Widget _metricCell(
    String label,
    String value,
    PdfColor valueColor,
    PdfColor labelColor,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, style: pw.TextStyle(fontSize: 9, color: labelColor)),
        pw.SizedBox(height: 4),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  /// Writes the PDF to local storage and opens the OS share sheet on mobile.
  Future<String> exportReport(PeriodReport report, {bool share = true}) async {
    final bytes = await buildPdfBytes(report);
    final dir = await _resolveExportDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final kind = report.frequency == PeriodFrequency.weekly
        ? 'weekly'
        : 'monthly';
    final fileName = 'halo_${kind}_report_$stamp.pdf';
    final filePath = p.join(dir.path, fileName);
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);

    if (share && (Platform.isAndroid || Platform.isIOS)) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(filePath, mimeType: 'application/pdf')],
          subject: 'Halo ${report.frequency.name} report',
        ),
      );
    }

    return filePath;
  }

  Future<Directory> _resolveExportDirectory() async {
    if (Platform.isLinux || Platform.isMacOS || Platform.isWindows) {
      final downloads = await getDownloadsDirectory();
      if (downloads != null && await downloads.exists()) {
        return downloads;
      }
      return getApplicationDocumentsDirectory();
    }
    return getTemporaryDirectory();
  }
}
