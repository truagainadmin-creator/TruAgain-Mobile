import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import '../controller/moderation_controller.dart';
import '../models/moderation_model.dart';

class ReportDialog extends StatefulWidget {
  final String contentId;
  final String contentType; // "post" or "comment"
  final String reportedUserId;

  const ReportDialog({
    super.key,
    required this.contentId,
    required this.contentType,
    required this.reportedUserId,
  });

  @override
  State<ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<ReportDialog> {
  final TextEditingController _reasonController = TextEditingController();
  final ModerationController _moderationController =
      Get.find<ModerationController>();
  ReportType _selectedType = ReportType.offensive;
  bool _isSubmitting = false;

  static const List<({ReportType type, String label})> _reportTypes = [
    (type: ReportType.offensive, label: 'Offensive Content'),
    (type: ReportType.spam, label: 'Spam'),
    (type: ReportType.inappropriate, label: 'Inappropriate Content'),
    (type: ReportType.violence, label: 'Violence or Harmful Content'),
    (type: ReportType.other, label: 'Other'),
  ];

  @override
  void initState() {
    super.initState();
    _reasonController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      showTruAgainSnack(
        context,
        'Please provide a reason for your report.',
        isError: true,
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final isReported = await _moderationController.reportContent(
        contentId: widget.contentId,
        contentType: widget.contentType,
        reportedUserId: widget.reportedUserId,
        reason: reason,
        type: _selectedType,
      );
      if (isReported && mounted) {
        Navigator.pop(context);
        showTruAgainSnack(
          context,
          'Report submitted. Thank you for helping keep the community safe.',
          isSuccess: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18.r)),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TruAgainSheetHeader(
              eyebrowIcon: Icons.flag_outlined,
              eyebrowText: 'CONTENT SAFETY',
              title: 'Report Content',
              subtitle: 'Tell us what issue you noticed with this ${widget.contentType}.',
              onClose: _isSubmitting ? null : () => Navigator.pop(context),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 18.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TruAgainFieldLabel('What type of issue are you reporting?'),
                  ..._reportTypes.map((option) {
                    final selected = _selectedType == option.type;
                    return Padding(
                      padding: EdgeInsets.only(bottom: 8.h),
                      child: InkWell(
                        onTap: () => setState(() => _selectedType = option.type),
                        borderRadius: BorderRadius.circular(10.r),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12.w,
                            vertical: 10.h,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? const Color(0xFFF0F6FF)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(10.r),
                            border: Border.all(
                              color: selected
                                  ? AppColors.primaryButtonColor
                                  : TruAgainUI.border,
                              width: selected ? 1.4 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                selected
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 18.sp,
                                color: selected
                                    ? AppColors.primaryButtonColor
                                    : TruAgainUI.textSecondary,
                              ),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Text(
                                  option.label,
                                  style: TextStyle(
                                    fontSize: 13.5.sp,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: TruAgainUI.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  SizedBox(height: 6.h),
                  const TruAgainFieldLabel('Additional Details *'),
                  TextField(
                    controller: _reasonController,
                    maxLines: 3,
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      color: TruAgainUI.textPrimary,
                    ),
                    decoration: TruAgainUI.inputDecoration(
                      hintText: 'Please provide additional details...',
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed:
                              _isSubmitting ? null : () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: TruAgainUI.textPrimary,
                            side: const BorderSide(color: TruAgainUI.border),
                            padding: EdgeInsets.symmetric(vertical: 12.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                          ),
                          child: Text(
                            'Cancel',
                            style: TextStyle(
                              fontSize: 13.5.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        flex: 2,
                        child: TruAgainPrimaryButton(
                          label: 'Submit Report',
                          height: 44.h,
                          backgroundColor: TruAgainUI.danger,
                          isLoading: _isSubmitting,
                          onPressed: (_isSubmitting ||
                                  _reasonController.text.trim().isEmpty)
                              ? null
                              : _submit,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
