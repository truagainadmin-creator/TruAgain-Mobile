import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/ai_buddy/view/chat_screen.dart';
import 'package:truagain/ai_buddy/view/image_search.dart';
import 'package:truagain/common/subscription_required_dialog.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/dean_office/view/write_dispute.dart';
import 'package:truagain/frat_houuse/controller/frat_house_controller.dart';
import '../../profile/controller/profile_controller.dart';

class WelcomeChatScreen extends StatefulWidget {
  const WelcomeChatScreen({super.key});

  @override
  State<WelcomeChatScreen> createState() => _WelcomeChatScreenState();
}

class _WelcomeChatScreenState extends State<WelcomeChatScreen> {
  final PostsContoller postsController = Get.put(PostsContoller());

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null && postsController.currentUser.value == null) {
      postsController.fetchCurrentUser(uid);
    }
  }

  bool _hasActiveAccess() {
    final user = postsController.currentUser.value ??
        (Get.isRegistered<ProfileController>()
            ? Get.find<ProfileController>().userModel.value
            : null);
    if (user == null) return false;
    return (user.isSubscribed && user.isSubscribedWithCourses) ||
        user.hasFreeTrial == true;
  }

  void _openGuarded(Widget Function() destination) {
    if (_hasActiveAccess()) {
      Get.to(destination);
    } else {
      showSubscriptionRequiredDialog(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: TruAgainAppBar(
        title: 'The Wizard',
        backgroundColor: Colors.white,
        showBackButton: Navigator.canPop(context),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16.w, 20.h, 16.w, 28.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              TruAgainBadgeChip.blue(
                'TRUAGAIN AI ASSISTANT',
                icon: Icons.auto_awesome_rounded,
              ),
              SizedBox(height: 12.h),
              Text(
                "Hi, I'm The Wizard",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 26.sp,
                  fontWeight: FontWeight.w800,
                  color: TruAgainUI.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              SizedBox(height: 6.h),
              Text(
                'Your Personal TruAgain AI Assistant',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: TruAgainUI.textSecondary,
                ),
              ),
              SizedBox(height: 22.h),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 11,
                      child: GestureDetector(
                        onTap: () => _openGuarded(
                          () => const DisputeDetailsScreen(),
                        ),
                        child: Container(
                          padding: EdgeInsets.all(16.w),
                          decoration: BoxDecoration(
                            color: AppColors.trustNavy,
                            borderRadius: BorderRadius.circular(20.r),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 42.w,
                                height: 42.w,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.edit_note_rounded,
                                  color: Colors.white,
                                  size: 22.sp,
                                ),
                              ),
                              SizedBox(height: 24.h),
                              Text(
                                'Hi! I am Your Personal Assistant',
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  height: 1.25,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                'The Wizard',
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w800,
                                  color: TruAgainUI.gold,
                                ),
                              ),
                              SizedBox(height: 8.h),
                              Text(
                                "Let's start writing your Dispute Letters",
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: const Color(0xFFCBD5E1),
                                  height: 1.35,
                                ),
                              ),
                              const Spacer(),
                              SizedBox(height: 16.h),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 12.w,
                                  vertical: 8.h,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryButtonColor,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'Start Writing',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.sp,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 6.w),
                                    Container(
                                      width: 22.w,
                                      height: 22.w,
                                      decoration: const BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.arrow_outward_rounded,
                                        size: 13.sp,
                                        color: AppColors.primaryButtonColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      flex: 10,
                      child: Column(
                        children: [
                          Expanded(
                            child: _WizardActionCard(
                              icon: Icons.chat_bubble_outline_rounded,
                              label: 'Start new\nChat',
                              onTap: () => _openGuarded(
                                () => const ChatScreen(),
                              ),
                            ),
                          ),
                          SizedBox(height: 12.h),
                          Expanded(
                            child: _WizardActionCard(
                              icon: Icons.image_search_rounded,
                              label: 'Search by\nImage',
                              onTap: () => _openGuarded(
                                () => const GPTImageSearchScreen(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 18.h),
              TruAgainPrimaryButton(
                label: 'Start Chat',
                icon: Icons.chat_outlined,
                onPressed: () => _openGuarded(() => const ChatScreen()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WizardActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _WizardActionCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18.r),
        child: Ink(
          padding: EdgeInsets.all(14.w),
          decoration: TruAgainUI.cardDecoration(radius: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 38.w,
                height: 38.w,
                decoration: const BoxDecoration(
                  color: AppColors.primaryButtonColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: Colors.white,
                  size: 18.sp,
                ),
              ),
              SizedBox(height: 18.h),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.w700,
                        color: TruAgainUI.textPrimary,
                        height: 1.25,
                      ),
                    ),
                  ),
                  SizedBox(width: 6.w),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 18.sp,
                    color: AppColors.primaryButtonColor,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
