import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import '../controller/profile_controller.dart';

class ContentSettingsScreen extends StatefulWidget {
  const ContentSettingsScreen({super.key});

  @override
  State<ContentSettingsScreen> createState() => _ContentSettingsScreenState();
}

class _ContentSettingsScreenState extends State<ContentSettingsScreen> {
  final ProfileController profileController = Get.find<ProfileController>();
  late String _selectedFilterLevel;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _selectedFilterLevel =
        profileController.userModel.value?.contentFilterLevel ?? 'medium';
  }

  Future<void> _updateFilterLevel(String level) async {
    final previous = _selectedFilterLevel;
    setState(() {
      _selectedFilterLevel = level;
      _isSaving = true;
    });
    try {
      await profileController.updateContentFilterLevel(level);
      if (mounted) {
        showTruAgainSnack(
          context,
          'Content filter set to ${level[0].toUpperCase()}${level.substring(1)}.',
          isSuccess: true,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _selectedFilterLevel = previous);
        showTruAgainSnack(
          context,
          'Failed to update content filter settings.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: const TruAgainAppBar(
        title: 'Content Settings',
        backgroundColor: Colors.white,
      ),
      body: Obx(() {
        final user = profileController.userModel.value;
        if (profileController.isLoading.value && user == null) {
          return const Center(child: CustomLoadingIndicator(size: 25));
        }

        if (user == null) {
          return Center(
            child: Text(
              'No user data found.',
              style: TextStyle(color: TruAgainUI.textSecondary),
            ),
          );
        }

        return SingleChildScrollView(
          padding: EdgeInsets.all(16.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TruAgainNavyBanner(
                eyebrowIcon: Icons.tune_rounded,
                eyebrowText: 'PREFERENCES',
                title: 'Content Settings',
                subtitle:
                    'Choose what you see in the community and manage the people you have blocked.',
              ),
              SizedBox(height: 16.h),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(18.w),
                decoration: TruAgainUI.cardDecoration(radius: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Content Filter Level',
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w800,
                              color: TruAgainUI.textPrimary,
                            ),
                          ),
                        ),
                        if (_isSaving)
                          SizedBox(
                            width: 16.w,
                            height: 16.w,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primaryButtonColor,
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'Choose how strictly you want to filter objectionable content:',
                      style: TextStyle(
                        fontSize: 12.5.sp,
                        color: TruAgainUI.textSecondary,
                      ),
                    ),
                    SizedBox(height: 14.h),
                    _FilterOptionCard(
                      title: 'Low',
                      description:
                          'Show all content. You may see posts that contain potentially offensive content.',
                      isSelected: _selectedFilterLevel == 'low',
                      onTap: () => _updateFilterLevel('low'),
                    ),
                    SizedBox(height: 10.h),
                    _FilterOptionCard(
                      title: 'Medium',
                      description:
                          'Posts with potentially offensive content will be shown with a warning.',
                      isSelected: _selectedFilterLevel == 'medium',
                      onTap: () => _updateFilterLevel('medium'),
                    ),
                    SizedBox(height: 10.h),
                    _FilterOptionCard(
                      title: 'High',
                      description:
                          'Hide or automatically filter out offensive content and potentially harmful posts.',
                      isSelected: _selectedFilterLevel == 'high',
                      onTap: () => _updateFilterLevel('high'),
                    ),
                    SizedBox(height: 16.h),
                    Divider(height: 1, color: TruAgainUI.border),
                    SizedBox(height: 16.h),
                    Text(
                      'Blocked Users',
                      style: TextStyle(
                        fontSize: 15.5.sp,
                        fontWeight: FontWeight.w800,
                        color: TruAgainUI.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      "Manage users you've blocked:",
                      style: TextStyle(
                        fontSize: 12.5.sp,
                        color: TruAgainUI.textSecondary,
                      ),
                    ),
                    SizedBox(height: 10.h),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => Get.toNamed('/blocked-users'),
                        borderRadius: BorderRadius.circular(12.r),
                        child: Ink(
                          padding: EdgeInsets.symmetric(
                            horizontal: 14.w,
                            vertical: 13.h,
                          ),
                          decoration: BoxDecoration(
                            color: TruAgainUI.surfaceSoft,
                            borderRadius: BorderRadius.circular(12.r),
                            border: Border.all(color: TruAgainUI.border),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34.w,
                                height: 34.w,
                                decoration: BoxDecoration(
                                  color: TruAgainUI.blueBg,
                                  borderRadius: BorderRadius.circular(9.r),
                                ),
                                child: Icon(
                                  Icons.block_rounded,
                                  size: 17.sp,
                                  color: AppColors.primaryButtonColor,
                                ),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: Text(
                                  'Manage Blocked Users',
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w600,
                                    color: TruAgainUI.textPrimary,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 20.sp,
                                color: TruAgainUI.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 16.h),
                    Divider(height: 1, color: TruAgainUI.border),
                    SizedBox(height: 16.h),
                    Text(
                      'Report Content',
                      style: TextStyle(
                        fontSize: 15.5.sp,
                        fontWeight: FontWeight.w800,
                        color: TruAgainUI.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'If you see objectionable content, please report it:',
                      style: TextStyle(
                        fontSize: 12.5.sp,
                        color: TruAgainUI.textSecondary,
                      ),
                    ),
                    SizedBox(height: 10.h),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(14.w),
                      decoration: BoxDecoration(
                        color: TruAgainUI.surfaceSoft,
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: TruAgainUI.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 32.w,
                            height: 32.w,
                            decoration: BoxDecoration(
                              color: TruAgainUI.goldBg,
                              borderRadius: BorderRadius.circular(9.r),
                            ),
                            child: Icon(
                              Icons.warning_amber_rounded,
                              size: 18.sp,
                              color: TruAgainUI.goldText,
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'How to Report Content',
                                  style: TextStyle(
                                    fontSize: 13.5.sp,
                                    fontWeight: FontWeight.w700,
                                    color: TruAgainUI.textPrimary,
                                  ),
                                ),
                                SizedBox(height: 3.h),
                                Text(
                                  'Tap the menu on any post or comment and select "Report".',
                                  style: TextStyle(
                                    fontSize: 12.5.sp,
                                    color: TruAgainUI.textSecondary,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 24.h),
            ],
          ),
        );
      }),
    );
  }
}

class _FilterOptionCard extends StatelessWidget {
  final String title;
  final String description;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterOptionCard({
    required this.title,
    required this.description,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12.r),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFF0F6FF) : Colors.white,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
              color: isSelected
                  ? AppColors.primaryButtonColor
                  : TruAgainUI.border,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: 1.h),
                child: Icon(
                  isSelected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 20.sp,
                  color: isSelected
                      ? AppColors.primaryButtonColor
                      : TruAgainUI.textSecondary,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.5.sp,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? AppColors.primaryButtonColor
                            : TruAgainUI.textPrimary,
                      ),
                    ),
                    SizedBox(height: 3.h),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 12.5.sp,
                        color: TruAgainUI.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
