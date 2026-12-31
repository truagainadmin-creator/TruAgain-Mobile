import 'dart:developer';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:truagain/auth/controller/api_controller.dart';
import 'package:truagain/common/app_message.dart';
import 'package:truagain/dean_office/credit_report_store.dart';

/// Reads a credit report PDF and asks the server to find its issues.
class OCRController extends GetxController {
  /// Lets the member pick a PDF and analyzes it. Returns true only when a new
  /// report was saved. Otherwise the earlier report stays as it was.
  Future<bool> pickAndProcessPdf() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      final path = picked?.files.single.path;
      if (path == null) return false; // The member closed the picker

      final text = await _readPdfText(path);
      if (text == null) {
        showAppMessage('Error',
            'We could not open this PDF. It may be damaged or locked with a password.',
            isError: true);
        return false;
      }
      if (text.trim().isEmpty) {
        showAppMessage('Error',
            'We could not find any text in this PDF. Please download the report again as a PDF. Scans and photos do not work.',
            isError: true);
        return false;
      }

      // Saves the report and shows its own message when something goes wrong
      final report = await APIController().getReportIssues(text);
      if (report == null) return false;

      await CreditReportStore.save(report, text,
          filename: picked!.files.single.name);
      return true;
    } catch (e) {
      log('Error analyzing credit report: $e');
      showAppMessage('Error', 'We could not read this PDF. Please try again.',
          isError: true);
      return false;
    }
  }

  /// The text of every page, or null when the file cannot be opened.
  Future<String?> _readPdfText(String path) async {
    final bytes = await File(path).readAsBytes();
    try {
      return await compute(_extractPdfText, bytes);
    } catch (e) {
      log('Could not open the PDF: $e');
      return null;
    }
  }
}

// Runs outside the main thread, so a long report does not freeze the app.
String _extractPdfText(List<int> bytes) {
  final document = PdfDocument(inputBytes: bytes);
  try {
    return PdfTextExtractor(document).extractText(layoutText: true);
  } finally {
    document.dispose();
  }
}
