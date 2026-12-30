import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/admin/widgets/admin_ui_components.dart'
    show TruAgainUserAvatar;
import 'package:truagain/auth/model/User_model.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/frat_houuse/controller/frat_house_controller.dart';
import 'package:truagain/frat_houuse/controller/moderation_controller.dart';
import 'package:truagain/frat_houuse/models/moderation_model.dart';

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  final ModerationController moderationController =
      Get.find<ModerationController>();
  final PostsContoller postsController = Get.find<PostsContoller>();
  final Map<String, Future<UserModel?>> _userFutureCache = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final uid = moderationController.currentUser.value?.id;
      if (uid != null) {
        moderationController.fetchBlockedUsers(uid);
      }
    });
  }

  Future<UserModel?> _getCachedUser(String userId) {
    return _userFutureCache.putIfAbsent(
      userId,
      () => postsController.getUserById(userId),
    );
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: const TruAgainAppBar(
        title: 'Blocked Users',
        backgroundColor: Colors.white,
      ),
      body: Obx(() {
        if (moderationController.isLoading.value) {
          return Center(child: CustomLoadingIndicator(size: 25.w));
        }

        return SingleChildScrollView(
          padding: EdgeInsets.all(16.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TruAgainNavyBanner(
                eyebrowIcon: Icons.shield_outlined,
                eyebrowText: 'SAFETY & MODERATION',
                title: 'Blocked Users',
                subtitle:
                    'Users listed here cannot interact with you and their posts remain hidden from your feed.',
              ),
              SizedBox(height: 16.h),
              if (moderationController.blockedUsers.isEmpty)
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(28.w),
                  decoration: TruAgainUI.cardDecoration(radius: 16),
                  child: Column(
                    children: [
                      Container(
                        width: 52.w,
                        height: 52.w,
                        decoration: const BoxDecoration(
                          color: TruAgainUI.blueBg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.verified_user_outlined,
                          size: 26.sp,
                          color: AppColors.primaryButtonColor,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        'No Blocked Users',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w700,
                          color: TruAgainUI.textPrimary,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        "You haven't blocked anyone from The Frat House community.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: TruAgainUI.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: moderationController.blockedUsers.length,
                  itemBuilder: (context, index) {
                    final BlockedUser blockedUser =
                        moderationController.blockedUsers[index];
                    return FutureBuilder<UserModel?>(
                      future: _getCachedUser(blockedUser.blockedUserId),
                      builder: (context, snapshot) {
                        final UserModel? user = snapshot.data;
                        final userName = user?.displayName ?? 'Community Member';
                        final userAvatar = user?.userAvatar ?? '';
                        final blockedDate = blockedUser.blockedAt
                            .toDate()
                            .toString()
                            .split(' ')
                            .first;

                        return Container(
                          margin: EdgeInsets.only(bottom: 10.h),
                          padding: EdgeInsets.all(14.w),
                          decoration: TruAgainUI.cardDecoration(),
                          child: Row(
                            children: [
                              TruAgainUserAvatar(
                                imageUrl: userAvatar,
                                name: userName,
                                radius: 22,
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      userName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14.5.sp,
                                        fontWeight: FontWeight.w700,
                                        color: TruAgainUI.textPrimary,
                                      ),
                                    ),
                                    SizedBox(height: 2.h),
                                    Text(
                                      'Blocked on $blockedDate',
                                      style: TextStyle(
                                        fontSize: 12.sp,
                                        color: TruAgainUI.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(width: 8.w),
                              OutlinedButton(
                                onPressed: () async {
                                  await moderationController.unblockUser(
                                    blockedUser.blockedUserId,
                                  );
                                  if (context.mounted) {
                                    showTruAgainSnack(
                                      context,
                                      '$userName unblocked.',
                                      isSuccess: true,
                                    );
                                  }
                                },
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: TruAgainUI.danger,
                                  backgroundColor: TruAgainUI.dangerBg,
                                  side: const BorderSide(
                                    color: TruAgainUI.dangerBorder,
                                  ),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12.w,
                                    vertical: 8.h,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(9.r),
                                  ),
                                ),
                                child: Text(
                                  'Unblock',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
            ],
          ),
        );
      }),
    );
  }
}
