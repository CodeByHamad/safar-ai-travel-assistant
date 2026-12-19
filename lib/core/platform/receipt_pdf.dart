import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

Future<Uint8List> buildReceiptPdf(Map<dynamic, dynamic> details) async {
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
