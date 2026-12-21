import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

Future<Uint8List> buildReceiptPdf(Map<dynamic, dynamic> details) async {
  if (details['sections'] is List) return _buildSectionedReceipt(details);
  final document = pw.Document(title: 'Safar Booking Receipt');
  final rows = <List<String>>[];
  if (details['rows'] is List) {
    for (final row in details['rows'] as List) {
      if (row is Map) {
        rows.add(['${row['label'] ?? ''}', '${row['value'] ?? ''}']);
      }
    }
  } else {
    for (final entry in details.entries) {
      if (entry.key == 'qrPng' ||
          entry.value == null ||
          '${entry.value}'.isEmpty) {
        continue;
      }
      final label = '${entry.key}'.replaceAllMapped(
        RegExp(r'[A-Z]'),
        (m) => ' ${m[0]}',
      );
      rows.add([label[0].toUpperCase() + label.substring(1), '${entry.value}']);
    }
  }
  final qr = details['qrPng'];
  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (_) => [
        pw.Text(
          'Safar',
          style: pw.TextStyle(
            fontSize: 28,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.teal800,
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Text(
          'Booking Receipt',
          style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 20),
        pw.TableHelper.fromTextArray(
          headers: ['Booking Detail', 'Information'],
          data: rows,
          headerDecoration: const pw.BoxDecoration(color: PdfColors.teal100),
          cellAlignment: pw.Alignment.centerLeft,
          cellPadding: const pw.EdgeInsets.all(8),
          columnWidths: {
            0: const pw.FlexColumnWidth(1),
            1: const pw.FlexColumnWidth(2),
          },
        ),
        if (qr is Uint8List) ...[
          pw.SizedBox(height: 20),
          pw.Center(
            child: pw.Image(pw.MemoryImage(qr), width: 130, height: 130),
          ),
          pw.Center(child: pw.Text('Booking QR Code')),
        ],
      ],
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text('Safar | ${context.pageNumber} / ${context.pagesCount}'),
      ),
    ),
  );
  return document.save();
}

Future<Uint8List> _buildSectionedReceipt(Map<dynamic, dynamic> details) async {
  final document = pw.Document(title: 'Safar Booking Receipt');
  final qr = details['qrPng'];
  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (_) => [
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(22),
          decoration: pw.BoxDecoration(
            color: PdfColors.teal800,
            borderRadius: pw.BorderRadius.circular(18),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                '${details['provider'] ?? 'Safar'}',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 18),
              pw.Text(
                '${details['subtitle'] ?? 'ONLINE BOOKING'}',
                style: const pw.TextStyle(
                  color: PdfColors.teal100,
                  fontSize: 10,
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Text(
                'Booking receipt',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                'Booking ID  ${details['bookingId']}',
                style: const pw.TextStyle(color: PdfColors.white, fontSize: 11),
              ),
            ],
          ),
        ),
        for (final section in details['sections'] as List)
          if (section is Map) ...[
            pw.SizedBox(height: 18),
            pw.Text(
              '${section['title']}',
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.teal800,
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey200, width: .5),
              columnWidths: {
                0: const pw.FlexColumnWidth(4),
                1: const pw.FlexColumnWidth(5),
              },
              children: [
                for (final row in section['rows'] as List)
                  if (row is Map)
                    pw.TableRow(
                      decoration: pw.BoxDecoration(
                        color: row['label'] == 'Total Paid'
                            ? PdfColors.teal50
                            : PdfColors.grey50,
                      ),
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(9),
                          child: pw.Text(
                            '${row['label']}',
                            style: const pw.TextStyle(
                              fontSize: 10,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(9),
                          child: pw.Text(
                            '${row['value']}',
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                              color: row['label'] == 'Total Paid'
                                  ? PdfColors.teal800
                                  : PdfColors.grey900,
                            ),
                          ),
                        ),
                      ],
                    ),
              ],
            ),
          ],
        if (qr is Uint8List) ...[
          pw.SizedBox(height: 22),
          pw.Center(
            child: pw.Column(
              children: [
                pw.Text(
                  'Booking QR Code',
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.teal800,
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Image(pw.MemoryImage(qr), width: 130, height: 130),
                pw.SizedBox(height: 8),
                pw.Text(
                  'Scan to look up and verify this booking.',
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ],
            ),
          ),
        ],
        pw.SizedBox(height: 18),
        pw.Center(
          child: pw.Text(
            'Thank you for choosing ${details['provider'] ?? 'Safar'}. Keep this receipt for your records.',
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ),
      ],
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Safar | ${context.pageNumber} / ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
        ),
      ),
    ),
  );
  return document.save();
}
