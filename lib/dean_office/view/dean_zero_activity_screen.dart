import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/common/tru_again_membership.dart';
import 'package:truagain/ai_buddy/controller/chat_controller.dart';
import 'package:truagain/common/app_data.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/nav_bar.dart';
import 'package:truagain/common/subscription_required_dialog.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/dean_office/controller/ocr_controller.dart';
import 'package:truagain/dean_office/view/write_dispute.dart';
import 'package:truagain/profile/controller/profile_controller.dart';
import 'package:url_launcher/url_launcher.dart';

class DeanZeroActivityScreen extends StatefulWidget {
  const DeanZeroActivityScreen({super.key});

  @override
  State<DeanZeroActivityScreen> createState() => _DeanZeroActivityScreenState();
}

class _DeanZeroActivityScreenState extends State<DeanZeroActivityScreen> {
  bool isLoading = false;
  bool isProcessingDocument = false;

  ChatController get chatController => Get.find<ChatController>();

  Future<void> getLoading() async {
    final storageController = chatController.localStorageController;
    final loading = await storageController.getLoading('ocr');

    if (mounted) {
      setState(() {
        isLoading = loading;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      getLoading();
      AppData.shared.loadFromSharedPreferences();
    });
  }

  @override
  void dispose() {
    final storageController = chatController.localStorageController;
    if (isProcessingDocument) {
      storageController.saveLoading('ocr', false);
    }
    super.dispose();
  }

  Future<void> _processPdf() async {
    final storageController = chatController.localStorageController;

    try {
      await storageController.saveLoading('ocr', true);
      if (mounted) {
        setState(() {
          isLoading = true;
          isProcessingDocument = true;
        });
      }

      final ocrController = OCRController();
      final bool success = await ocrController.pickAndProcessPdf();

      await storageController.saveLoading('ocr', false);

      if (mounted) {
        setState(() {
          isLoading = false;
          isProcessingDocument = false;
        });
      }

      await AppData.shared.loadFromSharedPreferences();

      if (success && mounted) {
        Get.back();
        Get.offAll(() => const CustomNavBar(), arguments: 1);
      }
    } catch (e) {
      await storageController.saveLoading('ocr', false);

      if (mounted) {
        setState(() {
          isLoading = false;
          isProcessingDocument = false;
        });
        showTruAgainSnack(
          context,
          'We could not read this PDF. Please try again.',
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const String smartCreditUrl = 'https://www.smartcredit.com/?PID=38584';

    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: TruAgainAppBar(
        showBackButton: false,
        centerTitle: false,
        showBottomDivider: true,
        titleWidget: Image.asset(
          'assets/images/brand/TruAgain_Primary_Color.png',
          height: 28.h,
          fit: BoxFit.contain,
        ),
      ),
      body: (isLoading || isProcessingDocument) &&
              AppData.shared.rawTextList.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CustomLoadingIndicator(size: 28.w),
                  SizedBox(height: 16.h),
                  Text(
                    'Analyzing your credit report...',
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: TruAgainUI.textPrimary,
                    ),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                const TruAgainNavyBanner(
                  eyebrowIcon: Icons.verified_user_outlined,
                  eyebrowText: 'Dean Office',
                  title: 'Credit Report Analysis',
                  subtitle:
                      'Upload your 3-bureau credit report PDF to inspect scores, negative items, and generate dispute letters.',
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(16.w),
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: 20.w,
                        vertical: 28.h,
                      ),
                      decoration: TruAgainUI.cardDecoration(),
                      child: Column(
                        children: [
                          Container(
                            width: 58.w,
                            height: 58.w,
                            decoration: BoxDecoration(
                              color: TruAgainUI.blueBg,
                              borderRadius: BorderRadius.circular(14.r),
                            ),
                            child: Icon(
                              Icons.find_in_page_outlined,
                              size: 28.sp,
                              color: AppColors.confidenceBlue,
                            ),
                          ),
                          SizedBox(height: 16.h),
                          Text(
                            'No Credit Report Uploaded Yet',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17.5.sp,
                              fontWeight: FontWeight.w700,
                              color: TruAgainUI.textPrimary,
                            ),
                          ),
                          SizedBox(height: 8.h),
                          Text(
                            'Upload your SmartCredit or 3-bureau PDF report to analyze scores and detect disputable items.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5.sp,
                              color: TruAgainUI.textSecondary,
                              height: 1.45,
                            ),
                          ),
                          SizedBox(height: 22.h),
                          TruAgainPrimaryButton(
                            label: 'Upload Credit Report PDF',
                            icon: Icons.upload_rounded,
                            onPressed: () {
                              final ProfileController profileController =
                                  Get.find<ProfileController>();
                              if (profileController
                                          .userModel.value?.isSubscribed ==
                                      false &&
                                  profileController
                                          .userModel.value?.hasFreeTrial ==
                                      false) {
                                showSubscriptionRequiredDialog(context);
                                return;
                              }
                              _processPdf();
                            },
                          ),
                          SizedBox(height: 10.h),
                          TruAgainSecondaryButton(
                            label: 'Manual Dispute Letter',
                            icon: Icons.edit_document,
                            onPressed: () {
                              if (!hasActiveMembership(
                                  Get.find<ProfileController>().userModel.value)) {
                                showSubscriptionRequiredDialog(context);
                                return;
                              }
                              Get.to(() => const DisputeDetailsScreen());
                            },
                          ),
                          SizedBox(height: 16.h),
                          const Divider(
                            height: 1,
                            color: TruAgainUI.mutedSurface,
                          ),
                          SizedBox(height: 10.h),
                          TextButton.icon(
                            onPressed: () async {
                              final uri = Uri.parse(smartCreditUrl);
                              if (await canLaunchUrl(uri)) {
                                await launchUrl(uri);
                              }
                            },
                            icon: Icon(
                              Icons.open_in_new_rounded,
                              size: 16.sp,
                              color: AppColors.confidenceBlue,
                            ),
                            label: Text(
                              'Need a report? Sign up for SmartCredit',
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w600,
                                color: AppColors.confidenceBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
