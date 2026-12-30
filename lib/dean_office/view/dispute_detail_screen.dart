import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:truagain/common/pdf_viewer_screen.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/dean_office/model/dispute_model.dart';

class DisputeDetailScreen extends StatelessWidget {
  final DisputeModel dispute;

  const DisputeDetailScreen({super.key, required this.dispute});

  String _formatDate(DateTime dateTime, {String format = 'MMM d, yyyy'}) {
    return DateFormat(format).format(dateTime);
  }

  TruAgainBadgeChip _statusChip() {
    switch (dispute.status) {
      case DisputeStatus.approved:
        return TruAgainBadgeChip.success('Approved');
      case DisputeStatus.rejected:
        return TruAgainBadgeChip.danger('Rejected');
      case DisputeStatus.pending:
        return TruAgainBadgeChip.gold('In Review');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: TruAgainAppBar(
        title: 'Dispute Details',
        showBottomDivider: true,
        onBackPressed: () => Get.back(),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              color: AppColors.trustNavy,
              padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 18.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 13.sp,
                        color: TruAgainUI.gold,
                      ),
                      SizedBox(width: 5.w),
                      Text(
                        'DISPUTE STATUS',
                        style: TextStyle(
                          fontSize: 10.5.sp,
                          fontWeight: FontWeight.w700,
                          color: TruAgainUI.gold,
                          letterSpacing: 0.85,
                        ),
                      ),
                      SizedBox(width: 10.w),
                      _statusChip(),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    dispute.title,
                    style: TextStyle(
                      fontSize: 19.sp,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.25,
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    'Submitted ${_formatDate(dispute.createdAt.toDate())}',
                    style: TextStyle(
                      fontSize: 12.5.sp,
                      color: Colors.white.withValues(alpha: 0.80),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(16.w),
                    decoration: TruAgainUI.cardDecoration(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DISPUTE INFORMATION',
                          style: TextStyle(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w700,
                            color: TruAgainUI.textSecondary,
                            letterSpacing: 0.75,
                          ),
                        ),
                        SizedBox(height: 12.h),
                        _buildInfoRow(
                          Icons.calendar_today_outlined,
                          'Created Date',
                          _formatDate(dispute.createdAt.toDate()),
                        ),
                        if (dispute.reviewedAt != null)
                          _buildInfoRow(
                            Icons.fact_check_outlined,
                            'Reviewed Date',
                            _formatDate(dispute.reviewedAt!.toDate()),
                          ),
                        if (dispute.reviewedBy != null)
                          _buildInfoRow(
                            Icons.person_outline,
                            'Reviewed By',
                            dispute.reviewedBy!,
                          ),
                        SizedBox(height: 12.h),
                        Text(
                          'DESCRIPTION',
                          style: TextStyle(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w700,
                            color: TruAgainUI.textSecondary,
                            letterSpacing: 0.75,
                          ),
                        ),
                        SizedBox(height: 6.h),
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: TruAgainUI.pageBg,
                            borderRadius: BorderRadius.circular(10.r),
                            border: Border.all(color: TruAgainUI.border),
                          ),
                          child: Text(
                            dispute.description,
                            style: TextStyle(
                              fontSize: 13.5.sp,
                              color: TruAgainUI.textPrimary,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (dispute.adminComment != null &&
                      dispute.adminComment!.isNotEmpty) ...[
                    SizedBox(height: 14.h),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: dispute.status == DisputeStatus.approved
                            ? TruAgainUI.successBg
                            : dispute.status == DisputeStatus.rejected
                                ? TruAgainUI.dangerBg
                                : TruAgainUI.goldBg,
                        borderRadius: BorderRadius.circular(14.r),
                        border: Border.all(
                          color: dispute.status == DisputeStatus.approved
                              ? TruAgainUI.successBorder
                              : dispute.status == DisputeStatus.rejected
                                  ? const Color(0xFFFECACA)
                                  : const Color(0x66D9A21B),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ADMIN RESPONSE',
                            style: TextStyle(
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w700,
                              color: dispute.status == DisputeStatus.approved
                                  ? TruAgainUI.successText
                                  : dispute.status == DisputeStatus.rejected
                                      ? TruAgainUI.danger
                                      : TruAgainUI.goldText,
                              letterSpacing: 0.75,
                            ),
                          ),
                          SizedBox(height: 6.h),
                          Text(
                            dispute.adminComment!,
                            style: TextStyle(
                              fontSize: 13.5.sp,
                              color: TruAgainUI.textPrimary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (dispute.status == DisputeStatus.approved &&
                      dispute.postGridResponse != null) ...[
                    SizedBox(height: 14.h),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(16.w),
                      decoration: TruAgainUI.cardDecoration(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TRACKING INFORMATION (POSTGRID)',
                            style: TextStyle(
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w700,
                              color: TruAgainUI.textSecondary,
                              letterSpacing: 0.75,
                            ),
                          ),
                          SizedBox(height: 10.h),
                          _buildPostGridInfo(dispute.postGridResponse!),
                        ],
                      ),
                    ),
                  ],
                  if (dispute.pdfUrls.isNotEmpty) ...[
                    SizedBox(height: 18.h),
                    Text(
                      'SUBMITTED DOCUMENTS',
                      style: TextStyle(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w700,
                        color: TruAgainUI.textSecondary,
                        letterSpacing: 0.75,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    ...dispute.pdfUrls.asMap().entries.map((entry) {
                      final index = entry.key;
                      final pdfUrl = entry.value;
                      return Padding(
                        padding: EdgeInsets.only(bottom: 8.h),
                        child: TruAgainPrimaryButton(
                          label: 'View PDF Document ${index + 1}',
                          icon: Icons.picture_as_pdf_outlined,
                          height: 46.h,
                          onPressed: () {
                            Get.to(() => PDFViewerScreen(
                                  pdfUrl: pdfUrl,
                                  title:
                                      '${dispute.title} - Document ${index + 1}',
                                ));
                          },
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 5.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16.sp, color: TruAgainUI.textSecondary),
          SizedBox(width: 8.w),
          SizedBox(
            width: 110.w,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
                color: TruAgainUI.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13.5.sp,
                fontWeight: FontWeight.w500,
                color: TruAgainUI.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPostGridInfo(Map<String, dynamic> response) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDetailItem(
          'Letter ID',
          response['id']?.toString() ?? dispute.letterId ?? 'N/A',
        ),
        _buildDetailItem('Status', response['status']?.toString() ?? 'Unknown'),
        _buildDetailItem(
          'Description',
          response['description']?.toString() ?? 'N/A',
        ),
        if (response['createdAt'] != null)
          _buildDetailItem(
            'Sent At',
            _formatDate(
              DateTime.parse(response['createdAt']),
              format: 'MMM d, yyyy h:mm a',
            ),
          ),
        _buildDetailItem(
          'Envelope',
          response['envelopeType']?.toString() ?? 'Standard',
        ),
        _buildDetailItem(
          'Color Print',
          response['color'] == true ? 'Yes' : 'No',
        ),
        _buildDetailItem(
          'Double Sided',
          response['doubleSided'] == true ? 'Yes' : 'No',
        ),
        if (response['expectedDeliveryDate'] != null)
          _buildDetailItem(
            'Expected Delivery',
            _formatDate(DateTime.parse(response['expectedDeliveryDate'])),
          ),
      ],
    );
  }

  Widget _buildDetailItem(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 3.5.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118.w,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5.sp,
                fontWeight: FontWeight.w600,
                color: TruAgainUI.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13.sp,
                color: TruAgainUI.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
