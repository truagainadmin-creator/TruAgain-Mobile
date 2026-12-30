import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/dean_office/view/send_dispute.dart';
import 'package:truagain/dean_office/view/upload_doc.dart';
import '../../ai_buddy/controller/chat_controller.dart';
import '../../auth/controller/api_controller.dart';
import '../../constants/colors.dart';

class CreditDisputeLetterScreen extends StatefulWidget {
  final String letter; // Passed from the previous screen
  final String name;
  final String accountNumber;
  final String natureOfDispute;
  final String address;
  final String zipCode;
  final String date;
  final String emailAddress;
  final String disputeReason;
  final String bankName;
  final String otherReason;
  final String FCRA;
  final String Metro2;
  final String CivilCase;
  final String demand;
  final bool hasAccountData;
  final List<Map<String, dynamic>> accounts;
  final List<Map<String, dynamic>>? selectedIssuesForAPI;
  final Map<String, dynamic>? userData;
  final int round;
  final bool isFinal;
  const CreditDisputeLetterScreen({super.key, 
    required this.letter, // Required as a parameter
    required this.name,
    required this.accountNumber,
    required this.natureOfDispute,
    required this.address,
    required this.zipCode,
    required this.date,
    required this.emailAddress,
    required this.disputeReason,
    required this.bankName,
    required this.otherReason,
    required this.FCRA,
    required this.Metro2,
    required this.CivilCase,
    required this.demand,
    required this.accounts,
    required this.hasAccountData,
    this.selectedIssuesForAPI,
    this.userData,
    required this.round,
    required this.isFinal,
    
  });

  @override
  State<CreditDisputeLetterScreen> createState() =>
      _CreditDisputeLetterScreenState();
}

class _CreditDisputeLetterScreenState extends State<CreditDisputeLetterScreen> {
  TextEditingController _letterController = TextEditingController();
  bool _isLoading = false;
  final chatController = Get.put(ChatController());
  final apiController = Get.put(APIController());

  @override
  void initState() {
    super.initState();
    _letterController.text = widget.letter; // Set the initial letter
  }

  @override
  void dispose() {
    _letterController.dispose();
    super.dispose();
  }

  Future<void> _regenerateLetter() async {
    setState(() {
      _isLoading = true;
    });

    try {
      String? regeneratedLetter;
      
      // Use new API if selectedIssuesForAPI and userData are available
      if (widget.selectedIssuesForAPI != null && widget.userData != null) {
        regeneratedLetter = await apiController.generateDisputeLetter(
          accounts: widget.accounts,
          user: widget.userData!,
          round: widget.round,
          isFinal: widget.isFinal,
        );
        
        if (regeneratedLetter != null) {
          setState(() {
            _letterController.text = regeneratedLetter!;
          });
        } else if (mounted) {
          showTruAgainSnack(
            context,
            'Failed to regenerate letter.',
            isError: true,
          );
        }
      } else {
        // Fallback to original method
        final originalLetter = await chatController.sendMessageGPT(
          hasAccountData: widget.hasAccountData,
          name: widget.name,
          accountNumber: widget.accountNumber,
          creditReport: widget.natureOfDispute,
          emailAddress: widget.emailAddress,
          date: DateTime.now().toString(),
          zipCode: widget.zipCode,
          address: widget.address,
          accounts: widget.accounts,
        );
        
        setState(() {
          _letterController.text = originalLetter;
        });
      }
    } catch (error) {
      debugPrint("Failed to regenerate letter: $error");
      if (mounted) {
        showTruAgainSnack(
          context,
          'Failed to regenerate letter. Please try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: const TruAgainAppBar(
        title: 'Credit Dispute Letter',
        backgroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TruAgainNavyBanner(
              eyebrowIcon: Icons.description_outlined,
              eyebrowText: 'DEAN OFFICE',
              title: 'Credit Dispute Letter',
              subtitle:
                  'Review or edit your generated letter below, download as PDF, or send it directly.',
            ),
            SizedBox(height: 16.h),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(16.w),
              decoration: TruAgainUI.cardDecoration(radius: 16),
              child: _isLoading
                  ? Padding(
                      padding: EdgeInsets.symmetric(vertical: 80.h),
                      child: const Center(child: CustomLoadingIndicator(size: 28)),
                    )
                  : TextField(
                      controller: _letterController,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      textAlign: TextAlign.start,
                      style: TextStyle(
                        fontSize: 13.5.sp,
                        color: TruAgainUI.textBody,
                        height: 1.5,
                      ),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Your dispute letter will appear here...',
                      ),
                    ),
            ),
            SizedBox(height: 14.h),
            Row(
              children: [
                Expanded(
                  child: TruAgainSecondaryButton(
                    label: 'Regenerate',
                    icon: Icons.rotate_left_rounded,
                    onPressed: _isLoading ? null : _regenerateLetter,
                  ),
                ),
                SizedBox(width: 10.w),
                SizedBox(
                  width: 52.h,
                  height: 52.h,
                  child: OutlinedButton(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: _letterController.text),
                      );
                      if (mounted) {
                        showTruAgainSnack(
                          context,
                          'Letter copied to clipboard!',
                          isSuccess: true,
                        );
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: TruAgainUI.textPrimary,
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: TruAgainUI.border),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: Icon(Icons.copy_rounded, size: 20.sp),
                  ),
                ),
              ],
            ),
            SizedBox(height: 10.h),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLoading ? null : generatePdf,
                    icon: Icon(Icons.download_outlined, size: 18.sp),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Download PDF',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 13.5.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryButtonColor,
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.primaryButtonColor),
                      padding: EdgeInsets.symmetric(vertical: 13.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isLoading
                        ? null
                        : () => Get.to(() => const UploadDocumentScreen()),
                    icon: Icon(Icons.send_rounded, size: 17.sp),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Send Dispute',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 13.5.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      backgroundColor: AppColors.primaryButtonColor,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 13.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 24.h),
          ],
        ),
      ),
    );
  }

  Future<void> generatePdf() async {
    final pdf = pw.Document();

    // Explicitly set the size to US Letter (8.5 x 11 inches)
    final pageFormat =
        const PdfPageFormat(612, 792) // 612 x 792 points for 8.5 x 11 inches
            .copyWith(
      marginTop: 36.0, // 0.5 inch margin (36 points)
      marginBottom: 36.0,
      marginLeft: 36.0,
      marginRight: 36.0,
    );

    // Get content from the text controller
    String content = _letterController.text.isNotEmpty
        ? _letterController.text
        : "No content available";

    final font = await PdfGoogleFonts.openSansRegular();
    final lines = content.split('\n');
    const lineHeight = 20.0; // Line height in points
    final linesPerPage =
        ((pageFormat.height - pageFormat.marginTop - pageFormat.marginBottom) /
                lineHeight)
            .floor();
    for (int i = 0; i < lines.length; i += linesPerPage) {
      final pageContent = lines
          .sublist(
            i,
            i + linesPerPage > lines.length ? lines.length : i + linesPerPage,
          )
          .join('\n');
      // Add page with content
      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          build: (pw.Context context) {
            return pw.Padding(
              padding: const pw.EdgeInsets.all(10.0),
              child: pw.Text(
                pageContent,
                style: pw.TextStyle(fontSize: 10, font: font),
              ),
            );
          },
        ),
      );
    }

    // Save the generated PDF to the device
    final outputDirectory = await getTemporaryDirectory();
    final outputPath = '${outputDirectory.path}/generated_dispute_letter.pdf';
    final file = File(outputPath);
    await file.writeAsBytes(await pdf.save());

    // Optionally, show the file path or allow the user to select the generated file
    print('PDF generated and saved to: $outputPath');

    // Optionally, allow printing or display the PDF to the user
    await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save());
  }
}
