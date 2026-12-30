import 'package:flutter/material.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

class BookPdfViewer extends StatelessWidget {
  final String pdfUrl;
  final String bookName;

  const BookPdfViewer({required this.pdfUrl, required this.bookName, super.key});

  @override
  Widget build(BuildContext context) {
    final PdfViewerController pdfViewerController = PdfViewerController();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: TruAgainAppBar(title: bookName),
      body: SfPdfViewer.network(
        pdfUrl,
        controller: pdfViewerController,
      ),
    );
  }
}
