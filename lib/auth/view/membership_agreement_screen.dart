import 'dart:developer';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:syncfusion_flutter_signaturepad/signaturepad.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/auth/controller/auth_controller.dart';

class MembershipAgreementScreen extends StatefulWidget {
  final VoidCallback? onAgreementSigned;
  
  const MembershipAgreementScreen({super.key, this.onAgreementSigned});

  @override
  State<MembershipAgreementScreen> createState() =>
      _MembershipAgreementScreenState();
}

class _MembershipAgreementScreenState extends State<MembershipAgreementScreen> {
  bool _agreed = false;
  final TextEditingController _nameController = TextEditingController();
  String? _signatureImageUrl;
  String? _agreementPdfUrl;

  String get _currentDate {
    final now = DateTime.now();
    return "${now.month}/${now.day}/${now.year}";
  }

  void _proceedToSignature() {
    if (_nameController.text.trim().isEmpty) {
      Get.snackbar('Error', 'Please enter your full name');
      return;
    }
    _showSignatureDialog();
  }

  void _showSignatureDialog() {
    final GlobalKey<SfSignaturePadState> signaturePadKey = GlobalKey();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          child: Container(
            width: 0.9.sw,
            height: 0.7.sh,
            padding: EdgeInsets.all(20.w),
            child: Column(
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Digital Signature",
                      style: TextStyle(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryButtonColor,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                SizedBox(height: 16.h),

                // Instructions
                Text(
                  "Please sign below with your finger or stylus",
                  style: TextStyle(
                    fontSize: 13.5.sp,
                    color: TruAgainUI.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 12.h),

                // Client Info
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                  decoration: BoxDecoration(
                    color: TruAgainUI.surfaceSoft,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: TruAgainUI.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          "Signing as: ${_nameController.text}",
                          style: TextStyle(
                            fontSize: 13.5.sp,
                            fontWeight: FontWeight.w600,
                            color: TruAgainUI.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        _currentDate,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: TruAgainUI.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 14.h),

                // Signature Pad
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: TruAgainUI.borderStrong),
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14.r),
                      child: SfSignaturePad(
                        key: signaturePadKey,
                        backgroundColor: Colors.white,
                        strokeColor: AppColors.trustNavy,
                        minimumStrokeWidth: 1.5,
                        maximumStrokeWidth: 3.5,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 16.h),

                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: TruAgainSecondaryButton(
                        label: "Clear",
                        height: 48.h,
                        onPressed: () {
                          signaturePadKey.currentState!.clear();
                        },
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: TruAgainSecondaryButton(
                        label: "Cancel",
                        isDanger: true,
                        height: 48.h,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: TruAgainPrimaryButton(
                        label: "Save",
                        height: 48.h,
                        onPressed: () async {
                          try {
                            await signaturePadKey.currentState!.toImage();
                          } catch (e) {
                            Get.snackbar(
                                'Error', 'Please provide your signature');
                            return;
                          }

                          debugPrint('Saving signature image');
                          await _saveSignatureImage(signaturePadKey);
                          debugPrint('Saving signature image 2');
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _saveSignatureImage(
      GlobalKey<SfSignaturePadState> signaturePadKey) async {
    try {
      // Convert signature to image
      ui.Image signatureImage = await signaturePadKey.currentState!.toImage();

      // Convert image to bytes
      ByteData? byteData =
          await signatureImage.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw Exception('Failed to convert signature to bytes');
      }

      Uint8List signatureBytes = byteData.buffer.asUint8List();

      // Save signature image locally for now (will be uploaded after signup)
      final Directory appDocDir = await getApplicationDocumentsDirectory();
      final String signatureFileName =
          'signature_${DateTime.now().millisecondsSinceEpoch}_${_nameController.text.replaceAll(' ', '_')}.png';
      final String localSignaturePath = '${appDocDir.path}/$signatureFileName';
      await File(localSignaturePath).writeAsBytes(signatureBytes);

      // Generate PDF with agreement and signature
      final Uint8List pdfBytes = await _generateAgreementPdf(signatureBytes);

      // Save PDF locally (will be uploaded to Firebase after successful signup)
      final String pdfFileName =
          'agreement_${DateTime.now().millisecondsSinceEpoch}_${_nameController.text.replaceAll(' ', '_')}.pdf';
      final String localPdfPath = '${appDocDir.path}/$pdfFileName';
      await File(localPdfPath).writeAsBytes(pdfBytes);

      // Store membership agreement data in auth controller (without Firebase URLs for now)
      final agreementData = {
        'accepted': true,
        'name': _nameController.text.trim(),
        'signature': _nameController.text.trim(),
        'localSignaturePath': localSignaturePath,
        'localPdfPath': localPdfPath,
        'date': DateTime.now().toIso8601String(),
      };

      // Get auth controller and store the agreement
      final authController = Get.find<AuthController>();
      await authController.storeMembershipAgreement(agreementData);

      log("signature saved locally");
      
      // Call the callback first to update parent state
      if (widget.onAgreementSigned != null) {
        widget.onAgreementSigned!();
      }
      
      // Close the signature dialog
      Navigator.of(context).pop();
      
      // Close the agreement modal and return to signup
      Navigator.of(context).pop(true);
    } catch (e) {
      log("Error saving signature: $e");
      Get.snackbar(
        'Error',
        'Failed to save signature. Please try again.',
        backgroundColor: Colors.red.shade100,
        colorText: Colors.red.shade800,
      );
    }
  }

  Future<Uint8List> _generateAgreementPdf(Uint8List signatureBytes) async {
    final pdf = pw.Document();

    // Create signature image for PDF
    final signatureImage = pw.MemoryImage(signatureBytes);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (pw.Context context) {
          return [
            // Header
            pw.Center(
              child: pw.Column(
                children: [
                  pw.Text(
                    'TruAgain Membership Agreement',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                    ),
                    textAlign: pw.TextAlign.center,
                  ),
                  pw.SizedBox(height: 10),
                  pw.Text(
                    'Effective Date: $_currentDate',
                    style: const pw.TextStyle(fontSize: 14),
                  ),
                  pw.SizedBox(height: 5),
                  pw.Text(
                    'Parties: This Agreement is made between TruAgain LLC ("Company") and the undersigned individual (${_nameController.text}).',
                    style: const pw.TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 20),

            // Section 1
            pw.Text(
              '1. Scope of Services',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              'The Client is purchasing access to the TruAgain platform, which includes the following:',
              style: const pw.TextStyle(fontSize: 12),
            ),
            pw.SizedBox(height: 5),
            ..._buildPdfBulletPoints([
              'Self-Guided Credit Education Tools',
              'Dispute assistance and document generation tools for: Collections, Charge-offs, Medical Bills, Late Payments, Hard Inquiries, Repossessions, Bankruptcies, Student Loans, Evictions, Public Records (e.g., liens, judgments)',
              'AI-Powered Dispute Letter Generator - Auto-generates letters with FCRA references, case law, and Metro 2 compliance — formatted like legal briefs',
              'Smart Upload & Account Marking System - Users upload credit reports, select accounts, and generate letters independently',
              'Mailroom Dashboard - Track USPS statuses, print letters, and log dispute history',
              'Built-in Learning - Access to eBooks and courses on credit repair, financial literacy, and how to launch a six-figure business',
              'FratHouse Community - Post wins, get support, and interact with others in a private members-only feed',
              'Referral Dashboard - Share your affiliate link, view referrals, and earn commissions from promoting the platform',
            ]),
            pw.SizedBox(height: 15),

            // Section 2
            pw.Text(
              '2. Legal Disclaimer',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              'TruAgain is not a credit repair organization or law firm.',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 5),
            ..._buildPdfBulletPoints([
              'We do not provide legal advice or act on behalf of clients',
              'All dispute letters are self-generated by the Client using tools provided',
              'Any actions taken with credit bureaus or creditors are the sole responsibility of the Client',
              'No guarantees are made regarding specific credit outcomes or deletions',
            ]),
            pw.SizedBox(height: 15),

            // Section 3
            pw.Text(
              '3. Membership Pricing',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            ..._buildPdfBulletPoints([
              'Monthly Plan: \$97/month, billed every 30 days',
              'Annual Plan: \$870/year, billed once per year',
              'No hidden fees. Cancel anytime. No prorated refunds once billing occurs',
            ]),
            pw.SizedBox(height: 15),

            // Section 4
            pw.Text(
              '4. Credit Monitoring Requirement',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              'Clients are required to maintain active SmartCredit or equivalent monitoring for best results. Without access to accurate reports, features like letter generation and dispute tracking may be limited.',
              style: const pw.TextStyle(fontSize: 12),
            ),
            pw.SizedBox(height: 15),

            // Section 5
            pw.Text(
              '5. Chargebacks & Refunds',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            ..._buildPdfBulletPoints([
              'No chargebacks allowed. You agree not to dispute charges with your bank once service access has begun',
              'Refunds will not be issued after login access is granted, due to the digital nature of the platform',
            ]),
            pw.SizedBox(height: 5),
            pw.Text(
              'Violations may result in legal action and damages up to ten (10) times the subscription amount.',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 15),

            // Section 6
            pw.Text(
              '6. Termination of Access',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              'Either party may terminate the agreement at any time. If the Client violates the terms or misuses the platform, access may be revoked without refund.',
              style: const pw.TextStyle(fontSize: 12),
            ),
            pw.SizedBox(height: 15),

            // Section 7
            pw.Text(
              '7. Non-Compete Clause',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              'Client agrees not to replicate, consult for, or create a competing credit education or software platform for a period of 12 months after termination, within the United States.',
              style: const pw.TextStyle(fontSize: 12),
            ),
            pw.SizedBox(height: 15),

            // Section 8
            pw.Text(
              '8. Entire Agreement',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              'This Agreement constitutes the entire understanding between the Company and Client. No verbal agreements or outside promises are binding unless in writing.',
              style: const pw.TextStyle(fontSize: 12),
            ),
            pw.SizedBox(height: 30),

            // Signature Section
            pw.Divider(),
            pw.SizedBox(height: 20),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Client Name: ${_nameController.text}',
                      style: pw.TextStyle(
                          fontSize: 12, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      'Date: $_currentDate',
                      style: const pw.TextStyle(fontSize: 12),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Client Signature:',
                      style: pw.TextStyle(
                          fontSize: 12, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 10),
                    pw.Container(
                      width: 200,
                      height: 60,
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: PdfColors.grey),
                      ),
                      child: pw.Center(
                        child: pw.Image(
                          signatureImage,
                          width: 180,
                          height: 50,
                          fit: pw.BoxFit.contain,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  List<pw.Widget> _buildPdfBulletPoints(List<String> points) {
    return points
        .map((point) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('• ',
                      style: pw.TextStyle(
                          fontSize: 12, fontWeight: pw.FontWeight.bold)),
                  pw.Expanded(
                    child:
                        pw.Text(point, style: const pw.TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ))
        .toList();
  }

  void _submitAgreement() async {
    if (_signatureImageUrl == null || _agreementPdfUrl == null) {
      Get.snackbar('Error', 'Please provide your signature first');
      _showSignatureDialog();
      return;
    }

    // Close modal with success result
    Navigator.of(context).pop(true);
  }

  void _declineAgreement() {
    // Close modal with false result to indicate agreement was declined
    Navigator.of(context).pop(false);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20.r),
      ),
      insetPadding: EdgeInsets.zero,
      backgroundColor: Colors.transparent,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20.r),
        child: WillPopScope(
          onWillPop: () async {
            // Prevent back button from dismissing without clearing signature
            _declineAgreement();
            return false; // We handle navigation ourselves
          },
          child: GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            child: Scaffold(
              backgroundColor: Colors.white,
              appBar: TruAgainAppBar(
                title: "Membership Agreement",
                isCloseButton: true,
                onBackPressed: _declineAgreement,
              ),
              body: SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 16.h),
                  child: Column(
                    children: [
                      // Agreement Content
                      Expanded(
                        child: Container(
                          decoration: TruAgainUI.cardDecoration(radius: 16),
                          child: SingleChildScrollView(
                            padding: EdgeInsets.all(18.w),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Center(
                                  child: Text(
                                    "TruAgain Membership Agreement",
                                    style: TextStyle(
                                      fontSize: 17.sp,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.trustNavy,
                                      letterSpacing: -0.2,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                SizedBox(height: 6.h),
                                Center(
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 10.w,
                                      vertical: 4.h,
                                    ),
                                    decoration: BoxDecoration(
                                      color: TruAgainUI.surfaceSoft,
                                      borderRadius: BorderRadius.circular(20.r),
                                      border: Border.all(
                                        color: TruAgainUI.border,
                                      ),
                                    ),
                                    child: Text(
                                      "Effective Date: $_currentDate",
                                      style: TextStyle(
                                        fontSize: 12.sp,
                                        fontWeight: FontWeight.w500,
                                        color: TruAgainUI.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(height: 12.h),
                                Text(
                                  "Parties: This Agreement is made between TruAgain LLC (\"Company\") and the undersigned individual (${_nameController.text.isNotEmpty ? _nameController.text : 'Client'}).",
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    height: 1.45,
                                    color: TruAgainUI.textBody,
                                  ),
                                ),
                                SizedBox(height: 16.h),

                                // Section 1
                                Text(
                                  "1. Scope of Services",
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.trustNavy,
                                  ),
                                ),
                                SizedBox(height: 6.h),
                                Text(
                                  "The Client is purchasing access to the TruAgain platform, which includes the following:",
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    height: 1.45,
                                    color: TruAgainUI.textBody,
                                  ),
                                ),
                                SizedBox(height: 8.h),
                                _buildBulletPoint("Self-Guided Credit Education Tools"),
                                _buildBulletPoint(
                                    "Dispute assistance and document generation tools for: Collections, Charge-offs, Medical Bills, Late Payments, Hard Inquiries, Repossessions, Bankruptcies, Student Loans, Evictions, Public Records (e.g., liens, judgments)"),
                                _buildBulletPoint(
                                    "AI-Powered Dispute Letter Generator - Auto-generates letters with FCRA references, case law, and Metro 2 compliance — formatted like legal briefs"),
                                _buildBulletPoint(
                                    "Smart Upload & Account Marking System - Users upload credit reports, select accounts, and generate letters independently"),
                                _buildBulletPoint(
                                    "Mailroom Dashboard - Track USPS statuses, print letters, and log dispute history"),
                                _buildBulletPoint(
                                    "Built-in Learning - Access to eBooks and courses on credit repair, financial literacy, and how to launch a six-figure business"),
                                _buildBulletPoint(
                                    "FratHouse Community - Post wins, get support, and interact with others in a private members-only feed"),
                                _buildBulletPoint(
                                    "Referral Dashboard - Share your affiliate link, view referrals, and earn commissions from promoting the platform"),
                                SizedBox(height: 16.h),

                                // Section 2
                                Text(
                                  "2. Legal Disclaimer",
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.trustNavy,
                                  ),
                                ),
                                SizedBox(height: 6.h),
                                Text(
                                  "TruAgain is not a credit repair organization or law firm.",
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w600,
                                    height: 1.45,
                                    color: TruAgainUI.textPrimary,
                                  ),
                                ),
                                SizedBox(height: 8.h),
                                _buildBulletPoint(
                                    "We do not provide legal advice or act on behalf of clients"),
                                _buildBulletPoint(
                                    "All dispute letters are self-generated by the Client using tools provided"),
                                _buildBulletPoint(
                                    "Any actions taken with credit bureaus or creditors are the sole responsibility of the Client"),
                                _buildBulletPoint(
                                    "No guarantees are made regarding specific credit outcomes or deletions"),
                                SizedBox(height: 16.h),

                                // Section 3
                                Text(
                                  "3. Membership Pricing",
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.trustNavy,
                                  ),
                                ),
                                SizedBox(height: 8.h),
                                _buildBulletPoint(
                                    "Monthly Plan: \$97/month, billed every 30 days"),
                                _buildBulletPoint(
                                    "Annual Plan: \$870/year, billed once per year"),
                                _buildBulletPoint(
                                    "No hidden fees. Cancel anytime. No prorated refunds once billing occurs"),
                                SizedBox(height: 16.h),

                                // Section 4
                                Text(
                                  "4. Credit Monitoring Requirement",
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.trustNavy,
                                  ),
                                ),
                                SizedBox(height: 6.h),
                                Text(
                                  "Clients are required to maintain active SmartCredit or equivalent monitoring for best results. Without access to accurate reports, features like letter generation and dispute tracking may be limited.",
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    height: 1.45,
                                    color: TruAgainUI.textBody,
                                  ),
                                ),
                                SizedBox(height: 16.h),

                                // Section 5
                                Text(
                                  "5. Chargebacks & Refunds",
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.trustNavy,
                                  ),
                                ),
                                SizedBox(height: 8.h),
                                _buildBulletPoint(
                                    "No chargebacks allowed. You agree not to dispute charges with your bank once service access has begun"),
                                _buildBulletPoint(
                                    "Refunds will not be issued after login access is granted, due to the digital nature of the platform"),
                                SizedBox(height: 8.h),
                                Text(
                                  "Violations may result in legal action and damages up to ten (10) times the subscription amount.",
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w600,
                                    height: 1.45,
                                    color: TruAgainUI.textPrimary,
                                  ),
                                ),
                                SizedBox(height: 16.h),

                                // Section 6
                                Text(
                                  "6. Termination of Access",
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.trustNavy,
                                  ),
                                ),
                                SizedBox(height: 6.h),
                                Text(
                                  "Either party may terminate the agreement at any time. If the Client violates the terms or misuses the platform, access may be revoked without refund.",
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    height: 1.45,
                                    color: TruAgainUI.textBody,
                                  ),
                                ),
                                SizedBox(height: 16.h),

                                // Section 7
                                Text(
                                  "7. Non-Compete Clause",
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.trustNavy,
                                  ),
                                ),
                                SizedBox(height: 6.h),
                                Text(
                                  "Client agrees not to replicate, consult for, or create a competing credit education or software platform for a period of 12 months after termination, within the United States.",
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    height: 1.45,
                                    color: TruAgainUI.textBody,
                                  ),
                                ),
                                SizedBox(height: 16.h),

                                // Section 8
                                Text(
                                  "8. Entire Agreement",
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.trustNavy,
                                  ),
                                ),
                                SizedBox(height: 6.h),
                                Text(
                                  "This Agreement constitutes the entire understanding between the Company and Client. No verbal agreements or outside promises are binding unless in writing.",
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    height: 1.45,
                                    color: TruAgainUI.textBody,
                                  ),
                                ),
                                SizedBox(height: 12.h),
                              ],
                            ),
                          ),
                        ),
                      ),

                      SizedBox(height: 14.h),

                      // Signature Status Display
                      if (_signatureImageUrl != null) ...[
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 14.w,
                            vertical: 12.h,
                          ),
                          decoration: BoxDecoration(
                            color: TruAgainUI.successBg,
                            border: Border.all(color: TruAgainUI.successBorder),
                            borderRadius: BorderRadius.circular(14.r),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                color: TruAgainUI.successIcon,
                                size: 22.sp,
                              ),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "Signature Captured",
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.w700,
                                        color: TruAgainUI.successText,
                                      ),
                                    ),
                                    Text(
                                      "Signed by: ${_nameController.text}",
                                      style: TextStyle(
                                        fontSize: 12.sp,
                                        color: TruAgainUI.successIcon,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: _showSignatureDialog,
                                child: Text(
                                  "Re-sign",
                                  style: TextStyle(
                                    color: TruAgainUI.successText,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12.5.sp,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 12.h),
                      ],

                      // Name Input and Agreement Checkbox
                      Container(
                        padding: EdgeInsets.all(14.w),
                        decoration: BoxDecoration(
                          color: TruAgainUI.surfaceSoft,
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(color: TruAgainUI.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const TruAgainFieldLabel("Client Information"),
                            TextField(
                              controller: _nameController,
                              textCapitalization: TextCapitalization.words,
                              style: TextStyle(
                                fontSize: 14.5.sp,
                                fontWeight: FontWeight.w500,
                                color: TruAgainUI.textPrimary,
                              ),
                              decoration: TruAgainUI.inputDecoration(
                                hintText: "Enter your full legal name",
                                prefixIcon: Icon(
                                  Icons.person_outline_rounded,
                                  color: TruAgainUI.textSecondary,
                                  size: 20.sp,
                                ),
                              ).copyWith(fillColor: Colors.white),
                              onChanged: (value) {
                                setState(() {});
                              },
                            ),
                            SizedBox(height: 12.h),
                            InkWell(
                              onTap: () {
                                setState(() {
                                  _agreed = !_agreed;
                                });
                              },
                              borderRadius: BorderRadius.circular(8.r),
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 2.h),
                                child: Row(
                                  children: [
                                    TruAgainCheckbox(
                                      value: _agreed,
                                      onChanged: (value) {
                                        setState(() {
                                          _agreed = value ?? false;
                                        });
                                      },
                                    ),
                                    SizedBox(width: 10.w),
                                    Expanded(
                                      child: Text(
                                        "I have read and agree to the terms of this Membership Agreement",
                                        style: TextStyle(
                                          fontSize: 12.5.sp,
                                          height: 1.35,
                                          color: TruAgainUI.textBody,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      SizedBox(height: 14.h),

                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: TruAgainSecondaryButton(
                              label: "Decline",
                              isDanger: true,
                              height: 50.h,
                              onPressed: _declineAgreement,
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: _signatureImageUrl == null
                                ? TruAgainPrimaryButton(
                                    label: "Proceed to Sign",
                                    height: 50.h,
                                    onPressed: (_agreed &&
                                            _nameController.text
                                                .trim()
                                                .isNotEmpty)
                                        ? _proceedToSignature
                                        : null,
                                  )
                                : TruAgainPrimaryButton(
                                    label: "Submit Agreement",
                                    height: 50.h,
                                    onPressed: _submitAgreement,
                                  ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBulletPoint(String text) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 3.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: EdgeInsets.only(top: 6.h, right: 8.w),
            width: 5.w,
            height: 5.w,
            decoration: const BoxDecoration(
              color: AppColors.confidenceBlue,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13.sp,
                height: 1.45,
                color: TruAgainUI.textBody,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
