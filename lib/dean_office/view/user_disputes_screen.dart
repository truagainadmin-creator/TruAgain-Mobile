import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/subscription_required_dialog.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/dean_office/controller/dispute_controller.dart';
import 'package:truagain/dean_office/model/dispute_model.dart';
import 'package:truagain/dean_office/view/dispute_detail_screen.dart';
import 'package:truagain/dean_office/view/upload_doc.dart';
import 'package:truagain/profile/controller/profile_controller.dart';

class UserDisputesScreen extends StatefulWidget {
  const UserDisputesScreen({super.key});

  @override
  State<UserDisputesScreen> createState() => _UserDisputesScreenState();
}

class _UserDisputesScreenState extends State<UserDisputesScreen> {
  final DisputeController _disputeController = Get.put(DisputeController());
  late final Stream<List<DisputeModel>> _userDisputesStream =
      _disputeController.getUserDisputesStream();
  final List<String> _bureauTabs = ['Equifax', 'Experian', 'TransUnion'];
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadDisputes();
  }

  Future<void> _loadDisputes() async {
    await _disputeController.fetchUserDisputes();
  }

  void _handleUploadTap() {
    final ProfileController profileController = Get.find<ProfileController>();
    if (profileController.userModel.value?.isSubscribed == false &&
        profileController.userModel.value?.hasFreeTrial == false) {
      showSubscriptionRequiredDialog(context);
      return;
    }
    Get.to(() => const UploadDocumentScreen())?.then((_) => _loadDisputes());
  }

  @override
  Widget build(BuildContext context) {
    final selectedBureau = _bureauTabs[_selectedIndex];

    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: const TruAgainAppBar(
        title: 'View Disputes',
        showBottomDivider: true,
      ),
      body: Column(
        children: [
          TruAgainNavyBanner(
            eyebrowIcon: Icons.verified_user_outlined,
            eyebrowText: 'Bureau Tracking',
            title: 'Your Disputes',
            subtitle:
                'Track submitted dispute letters and bureau review statuses across Equifax, Experian, and TransUnion.',
            bottomContent: ElevatedButton.icon(
              onPressed: _handleUploadTap,
              icon: Icon(Icons.upload_rounded, size: 17.sp),
              label: Text(
                'Upload Dispute PDF',
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.confidenceBlue,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 9.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: EdgeInsets.all(4.w),
                  decoration: BoxDecoration(
                    color: TruAgainUI.mutedSurface,
                    borderRadius: BorderRadius.circular(11.r),
                  ),
                  child: Row(
                    children: List.generate(_bureauTabs.length, (index) {
                      final isSelected = index == _selectedIndex;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedIndex = index),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: EdgeInsets.symmetric(vertical: 9.h),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.confidenceBlue
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8.r),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _bureauTabs[index],
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: isSelected
                                    ? Colors.white
                                    : TruAgainUI.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                SizedBox(height: 10.h),
                TruAgainBadgeChip.neutral(
                  '$selectedBureau Credit Report',
                  icon: Icons.description_outlined,
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: TruAgainUI.border),
          Expanded(child: _buildDisputesList(selectedBureau)),
        ],
      ),
    );
  }

  Widget _buildDisputesList(String bureauName) {
    return RefreshIndicator(
      onRefresh: _loadDisputes,
      color: AppColors.confidenceBlue,
      child: Obx(() {
        if (_disputeController.isLoading.value) {
          return Center(child: CustomLoadingIndicator(size: 36.w));
        }

        return StreamBuilder<List<DisputeModel>>(
          stream: _userDisputesStream,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !_disputeController.isLoading.value) {
              return Center(child: CustomLoadingIndicator(size: 36.w));
            }

            if (snapshot.hasError) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Could not load your disputes. Please try again later.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            final allDisputes = snapshot.data ?? [];
            final filteredDisputes = allDisputes.where((dispute) {
              return dispute.bureauAddress
                      ?.toLowerCase()
                      .contains(bureauName.toLowerCase()) ??
                  false;
            }).toList();

            if (filteredDisputes.isEmpty) {
              return ListView(
                padding: EdgeInsets.all(16.w),
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 20.w,
                      vertical: 38.h,
                    ),
                    decoration: TruAgainUI.cardDecoration(),
                    child: Column(
                      children: [
                        Container(
                          width: 54.w,
                          height: 54.w,
                          decoration: const BoxDecoration(
                            color: TruAgainUI.blueBg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.edit_document,
                            size: 24.sp,
                            color: AppColors.confidenceBlue,
                          ),
                        ),
                        SizedBox(height: 14.h),
                        Text(
                          'No $bureauName Disputes Yet',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w700,
                            color: TruAgainUI.textPrimary,
                          ),
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          'Your submitted $bureauName dispute letters and status updates will appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: TruAgainUI.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
              itemCount: filteredDisputes.length,
              separatorBuilder: (_, __) => SizedBox(height: 12.h),
              itemBuilder: (context, index) {
                return DisputeCard(dispute: filteredDisputes[index]);
              },
            );
          },
        );
      }),
    );
  }
}

class DisputeCard extends StatelessWidget {
  final DisputeModel dispute;

  const DisputeCard({
    super.key,
    required this.dispute,
  });

  String _formatDate(DateTime dateTime) {
    return DateFormat('MMM d, yyyy').format(dateTime);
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
    return InkWell(
      onTap: () => Get.to(() => DisputeDetailScreen(dispute: dispute)),
      borderRadius: BorderRadius.circular(14.r),
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: TruAgainUI.cardDecoration(radius: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 13.sp,
                  color: TruAgainUI.textSecondary,
                ),
                SizedBox(width: 5.w),
                Text(
                  _formatDate(dispute.createdAt.toDate()),
                  style: TextStyle(
                    fontSize: 12.5.sp,
                    color: TruAgainUI.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                _statusChip(),
              ],
            ),
            SizedBox(height: 10.h),
            Text(
              dispute.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15.5.sp,
                fontWeight: FontWeight.w700,
                color: TruAgainUI.textPrimary,
              ),
            ),
            if (dispute.description.trim().isNotEmpty) ...[
              SizedBox(height: 4.h),
              Text(
                dispute.description.trim(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.sp,
                  color: TruAgainUI.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
            if (dispute.status != DisputeStatus.pending &&
                dispute.adminComment != null &&
                dispute.adminComment!.trim().isNotEmpty) ...[
              SizedBox(height: 12.h),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: dispute.status == DisputeStatus.approved
                      ? TruAgainUI.successBg
                      : TruAgainUI.dangerBg,
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(
                    color: dispute.status == DisputeStatus.approved
                        ? TruAgainUI.successBorder
                        : const Color(0xFFFECACA),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ADMIN COMMENT',
                      style: TextStyle(
                        fontSize: 10.sp,
                        fontWeight: FontWeight.w700,
                        color: dispute.status == DisputeStatus.approved
                            ? TruAgainUI.successText
                            : TruAgainUI.danger,
                        letterSpacing: 0.6,
                      ),
                    ),
                    SizedBox(height: 3.h),
                    Text(
                      dispute.adminComment!,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: dispute.status == DisputeStatus.approved
                            ? TruAgainUI.successText
                            : const Color(0xFF991B1B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            SizedBox(height: 12.h),
            const Divider(height: 1, color: TruAgainUI.mutedSurface),
            SizedBox(height: 8.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (dispute.status == DisputeStatus.approved &&
                    dispute.postGridResponse != null)
                  TextButton.icon(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (dialogCtx) => Dialog(
                          backgroundColor: Colors.white,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16.r),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TruAgainSheetHeader(
                                eyebrowIcon: Icons.local_shipping_outlined,
                                eyebrowText: 'PostGrid Tracking',
                                title: 'Letter Status',
                                onClose: () => Navigator.pop(dialogCtx),
                              ),
                              Padding(
                                padding: EdgeInsets.all(18.w),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Status: ${dispute.postGridResponse?['status'] ?? 'Unknown'}',
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.w600,
                                        color: TruAgainUI.textPrimary,
                                      ),
                                    ),
                                    if (dispute.postGridResponse?['description'] !=
                                        null) ...[
                                      SizedBox(height: 6.h),
                                      Text(
                                        'Description: ${dispute.postGridResponse?['description']}',
                                        style: TextStyle(
                                          fontSize: 13.sp,
                                          color: TruAgainUI.textBody,
                                        ),
                                      ),
                                    ],
                                    SizedBox(height: 6.h),
                                    Text(
                                      'Created: ${DateFormat('MMM d, yyyy h:mm a').format(DateTime.parse(dispute.postGridResponse?['createdAt'] ?? DateTime.now().toIso8601String()))}',
                                      style: TextStyle(
                                        fontSize: 12.5.sp,
                                        color: TruAgainUI.textSecondary,
                                      ),
                                    ),
                                    SizedBox(height: 16.h),
                                    TruAgainSecondaryButton(
                                      label: 'Close',
                                      height: 42.h,
                                      onPressed: () => Navigator.pop(dialogCtx),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                    icon: Icon(
                      Icons.local_shipping_outlined,
                      size: 16.sp,
                      color: AppColors.confidenceBlue,
                    ),
                    label: const Text('Tracking'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.confidenceBlue,
                      minimumSize: Size.zero,
                      padding: EdgeInsets.zero,
                    ),
                  )
                else
                  const SizedBox.shrink(),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.visibility_outlined,
                      size: 15.sp,
                      color: AppColors.confidenceBlue,
                    ),
                    SizedBox(width: 5.w),
                    Text(
                      'View Details',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                        color: AppColors.confidenceBlue,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
