import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Saves a finished dispute letter as a US Letter PDF, with as many pages as
/// the text needs.
Future<File> createLetterPdf(String text) async {
  final font = await PdfGoogleFonts.openSansRegular();
  final pdf = pw.Document()
    ..addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(46),
        maxPages: 100,
        build: (_) => [
          for (final line in text.split('\n'))
            pw.Text(
              line.isEmpty ? ' ' : line,
              style: pw.TextStyle(fontSize: 10, font: font, lineSpacing: 2),
            ),
        ],
      ),
    );

  final directory = await getTemporaryDirectory();
  final file = File('${directory.path}/credit-dispute-letter.pdf');
  return file.writeAsBytes(await pdf.save());
}
