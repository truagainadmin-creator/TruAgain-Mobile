import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/admin/widgets/admin_ui_components.dart'
    show TruAgainUserAvatar;
import 'package:truagain/ai_buddy/view/chat_screen.dart';
import 'package:truagain/auth/controller/auth_controller.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/nav_bar.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/dean_office/view/user_disputes_screen.dart';
import 'package:truagain/frat_houuse/view/posts_feed.dart';
import 'package:truagain/profile/view/profile_detail_screen.dart';
import 'package:truagain/referal/view/referal_main_view.dart';
import 'package:truagain/stripe/view/subscription_screen.dart';
import '../controller/profile_controller.dart';
import 'content_settings_screen.dart';
import 'privacy_policy.dart';
import 'terms_and_conditions.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ProfileController controller = Get.isRegistered<ProfileController>()
      ? Get.find<ProfileController>()
      : Get.put(ProfileController());
  final AuthController auth = Get.isRegistered<AuthController>()
      ? Get.find<AuthController>()
      : Get.put(AuthController());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (controller.userModel.value == null) {
        controller.fetchUser();
      }
    });
  }

  void _open(Widget page) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => page),
    );
  }

  void _showChangePasswordModal() {
    final oldPassController = TextEditingController();
    final newPassController = TextEditingController();
    final confirmPassController = TextEditingController();
    bool obscureOld = true;
    bool obscureNew = true;
    bool obscureConfirm = true;
    bool isSaving = false;
    String? inlineError;

    showDialog<void>(
      context: context,
      barrierDismissible: !isSaving,
      barrierColor: Colors.black54,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setModalState) {
            Future<void> submit() async {
              final oldPass = oldPassController.text.trim();
              final newPass = newPassController.text.trim();
              final confirmPass = confirmPassController.text.trim();

              if (oldPass.isEmpty || newPass.isEmpty || confirmPass.isEmpty) {
                setModalState(() {
                  inlineError = 'Please complete all password fields.';
                });
                return;
              }
              if (newPass.length < 6) {
                setModalState(() {
                  inlineError = 'New password must be at least 6 characters.';
                });
                return;
              }
              if (newPass != confirmPass) {
                setModalState(() {
                  inlineError = 'New password and confirmation do not match.';
                });
                return;
              }

              final currentUser = FirebaseAuth.instance.currentUser;
              final email = currentUser?.email ?? '';
              if (currentUser == null || email.isEmpty) {
                setModalState(() {
                  inlineError =
                      'Email/password authentication is not configured for this account.';
                });
                return;
              }

              setModalState(() {
                isSaving = true;
                inlineError = null;
              });

              try {
                final credential = EmailAuthProvider.credential(
                  email: email,
                  password: oldPass,
                );
                await currentUser.reauthenticateWithCredential(credential);
                await currentUser.updatePassword(newPass);
                await controller.fetchUser();
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
                if (mounted) {
                  showTruAgainSnack(
                    context,
                    'Your password has been updated.',
                    isSuccess: true,
                  );
                }
              } on FirebaseAuthException catch (e) {
                setModalState(() {
                  isSaving = false;
                  if (e.code == 'wrong-password' ||
                      e.code == 'invalid-credential') {
                    inlineError = 'Your current password is incorrect.';
                  } else if (e.code == 'weak-password') {
                    inlineError = 'Please choose a stronger password.';
                  } else {
                    inlineError =
                        e.message ?? 'Could not update your password.';
                  }
                });
              } catch (e) {
                setModalState(() {
                  isSaving = false;
                  inlineError = 'Could not update password. Please try again.';
                });
              }
            }

            return Dialog(
              backgroundColor: Colors.white,
              insetPadding:
                  EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18.r),
              ),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TruAgainSheetHeader(
                      eyebrowIcon: Icons.vpn_key_outlined,
                      eyebrowText: 'ACCOUNT SECURITY',
                      title: 'Change Your Password',
                      subtitle:
                          'Update your account password to keep your profile secure.',
                      onClose: isSaving
                          ? null
                          : () => Navigator.of(dialogContext).pop(),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 18.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (inlineError != null) ...[
                            Container(
                              width: double.infinity,
                              padding: EdgeInsets.all(10.w),
                              decoration: BoxDecoration(
                                color: TruAgainUI.dangerBg,
                                borderRadius: BorderRadius.circular(10.r),
                                border: Border.all(
                                  color: TruAgainUI.dangerBorder,
                                ),
                              ),
                              child: Text(
                                inlineError!,
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: TruAgainUI.danger,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            SizedBox(height: 12.h),
                          ],
                          const TruAgainFieldLabel('Enter Old Password'),
                          TextField(
                            controller: oldPassController,
                            obscureText: obscureOld,
                            onChanged: (_) => setModalState(() {}),
                            decoration: TruAgainUI.inputDecoration(
                              hintText: 'Current password',
                              prefixIcon: Icon(
                                Icons.lock_outline,
                                size: 18.sp,
                                color: TruAgainUI.textSecondary,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  obscureOld
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 18.sp,
                                  color: TruAgainUI.textSecondary,
                                ),
                                onPressed: () => setModalState(
                                    () => obscureOld = !obscureOld),
                              ),
                            ),
                          ),
                          SizedBox(height: 12.h),
                          const TruAgainFieldLabel('Enter New Password'),
                          TextField(
                            controller: newPassController,
                            obscureText: obscureNew,
                            onChanged: (_) => setModalState(() {}),
                            decoration: TruAgainUI.inputDecoration(
                              hintText: 'At least 6 characters',
                              prefixIcon: Icon(
                                Icons.lock_reset_outlined,
                                size: 18.sp,
                                color: TruAgainUI.textSecondary,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  obscureNew
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 18.sp,
                                  color: TruAgainUI.textSecondary,
                                ),
                                onPressed: () => setModalState(
                                    () => obscureNew = !obscureNew),
                              ),
                            ),
                          ),
                          SizedBox(height: 12.h),
                          const TruAgainFieldLabel('Confirm New Password'),
                          TextField(
                            controller: confirmPassController,
                            obscureText: obscureConfirm,
                            onChanged: (_) => setModalState(() {}),
                            decoration: TruAgainUI.inputDecoration(
                              hintText: 'Re-enter new password',
                              prefixIcon: Icon(
                                Icons.verified_user_outlined,
                                size: 18.sp,
                                color: TruAgainUI.textSecondary,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  obscureConfirm
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 18.sp,
                                  color: TruAgainUI.textSecondary,
                                ),
                                onPressed: () => setModalState(
                                    () => obscureConfirm = !obscureConfirm),
                              ),
                            ),
                          ),
                          SizedBox(height: 16.h),
                          TruAgainPrimaryButton(
                            label: 'Change Password',
                            isLoading: isSaving,
                            onPressed: (isSaving ||
                                    oldPassController.text.trim().isEmpty ||
                                    newPassController.text.trim().isEmpty ||
                                    confirmPassController.text.trim().isEmpty)
                                ? null
                                : submit,
                          ),
                          SizedBox(height: 8.h),
                          Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton(
                              onPressed: isSaving
                                  ? null
                                  : () => Navigator.of(dialogContext).pop(),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: TruAgainUI.textPrimary,
                                side: BorderSide(color: TruAgainUI.border),
                                padding: EdgeInsets.symmetric(
                                  horizontal: 18.w,
                                  vertical: 10.h,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10.r),
                                ),
                              ),
                              child: Text(
                                'Cancel',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: TruAgainAppBar(
        title: 'Account & Profile',
        backgroundColor: Colors.white,
      ),
      body: Obx(() {
        final user = controller.userModel.value;
        if (controller.isLoading.value && user == null) {
          return const Center(child: CustomLoadingIndicator(size: 28));
        }

        final displayName = user?.displayName ?? 'TruAgain Member';
        final email = user?.email ?? '';
        final isSubscribed = user?.isSubscribed == true;

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Navy hero banner with non-overlapping profile card
              Stack(
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    bottom: 120.h,
                    child: Container(color: AppColors.trustNavy),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Account & Profile',
                          style: TextStyle(
                            fontSize: 22.sp,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.3,
                          ),
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          'Manage your TruAgain membership, preferences, and security.',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: const Color(0xFFCBD5E1),
                            height: 1.35,
                          ),
                        ),
                        SizedBox(height: 16.h),
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(18.w),
                          decoration: TruAgainUI.cardDecoration(radius: 18),
                          child: Column(
                            children: [
                          Container(
                            padding: EdgeInsets.all(3.w),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.primaryButtonColor,
                                width: 2,
                              ),
                            ),
                            child: TruAgainUserAvatar(
                              imageUrl: user?.userAvatar,
                              name: displayName,
                              radius: 36,
                            ),
                          ),
                          SizedBox(height: 12.h),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8.w,
                            runSpacing: 6.h,
                            children: [
                              Text(
                                displayName,
                                style: TextStyle(
                                  fontSize: 19.sp,
                                  fontWeight: FontWeight.w800,
                                  color: TruAgainUI.textPrimary,
                                ),
                              ),
                              isSubscribed
                                  ? TruAgainBadgeChip.success(
                                      'Active Member',
                                      icon: Icons.verified_rounded,
                                    )
                                  : TruAgainBadgeChip.neutral(
                                      'Free Account',
                                      icon: Icons.auto_awesome_outlined,
                                    ),
                            ],
                          ),
                          if (email.isNotEmpty) ...[
                            SizedBox(height: 4.h),
                            Text(
                              email,
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: TruAgainUI.textSecondary,
                              ),
                            ),
                          ],
                          SizedBox(height: 10.h),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8.w,
                            runSpacing: 6.h,
                            children: [
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 12.w,
                                  vertical: 5.h,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.confidenceBlue
                                      .withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(20.r),
                                  border: Border.all(
                                    color: AppColors.confidenceBlue
                                        .withValues(alpha: 0.18),
                                  ),
                                ),
                                child: Text(
                                  '${controller.userModel.value?.followers.length ?? 0} Followers',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.trustNavy,
                                  ),
                                ),
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 12.w,
                                  vertical: 5.h,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.confidenceBlue
                                      .withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(20.r),
                                  border: Border.all(
                                    color: AppColors.confidenceBlue
                                        .withValues(alpha: 0.18),
                                  ),
                                ),
                                child: Text(
                                  '${controller.userModel.value?.following.length ?? 0} Following',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.trustNavy,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 14.h),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      _open(const ProfileDetailScreen()),
                                  icon: Icon(
                                    Icons.manage_accounts_outlined,
                                    size: 16.sp,
                                  ),
                                  label: Text(
                                    'Edit Profile',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: TruAgainUI.textPrimary,
                                    side: BorderSide(color: TruAgainUI.border),
                                    padding:
                                        EdgeInsets.symmetric(vertical: 11.h),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(11.r),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _showChangePasswordModal,
                                  icon: Icon(
                                    Icons.vpn_key_outlined,
                                    size: 16.sp,
                                  ),
                                  label: Text(
                                    'Change Password',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    elevation: 0,
                                    backgroundColor:
                                        AppColors.primaryButtonColor,
                                    foregroundColor: Colors.white,
                                    padding:
                                        EdgeInsets.symmetric(vertical: 11.h),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(11.r),
                                    ),
                                  ),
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
                ],
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 28.h),
                child: Column(
                  children: [
                    _ProfileMenuGroup(
                      title: 'CONTENT & TOOLS',
                      items: [
                        _ProfileMenuItem(
                          icon: Icons.grid_view_rounded,
                          label: 'Dashboard',
                          onTap: () => Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(
                              builder: (_) => const CustomNavBar(),
                            ),
                            (route) => false,
                          ),
                        ),
                        _ProfileMenuItem(
                          icon: Icons.people_outline_rounded,
                          label: 'The Frat House',
                          onTap: () => _open(
                            const PostsFeed(isAutomaticallyImplyLeading: true),
                          ),
                        ),
                        _ProfileMenuItem(
                          icon: Icons.assignment_outlined,
                          label: 'View Disputes',
                          onTap: () => _open(const UserDisputesScreen()),
                        ),
                        _ProfileMenuItem(
                          icon: Icons.smart_toy_outlined,
                          label: 'The Wizard',
                          onTap: () => _open(const ChatScreen()),
                        ),
                        _ProfileMenuItem(
                          icon: Icons.credit_card_outlined,
                          label: 'Subscriptions',
                          onTap: () => _open(const MembershipScreen()),
                        ),
                        _ProfileMenuItem(
                          icon: Icons.card_giftcard_outlined,
                          label: 'Referral Program',
                          onTap: () => _open(const ReferralOverviewScreen()),
                        ),
                      ],
                    ),
                    SizedBox(height: 14.h),
                    _ProfileMenuGroup(
                      title: 'PREFERENCES & SECURITY',
                      items: [
                        _ProfileMenuItem(
                          icon: Icons.tune_rounded,
                          label: 'Content Moderation',
                          onTap: () => _open(const ContentSettingsScreen()),
                        ),
                        _ProfileMenuItem(
                          icon: Icons.support_agent_rounded,
                          label: 'Support',
                          onTap: () => Get.toNamed('/support'),
                        ),
                        _ProfileMenuItem(
                          icon: Icons.verified_user_outlined,
                          label: 'Privacy Policy',
                          onTap: () => _open(const PrivacyPolicyScreen()),
                        ),
                        _ProfileMenuItem(
                          icon: Icons.description_outlined,
                          label: 'Terms of Service',
                          onTap: () => _open(const TermsOfService()),
                        ),
                        _ProfileMenuItem(
                          icon: Icons.delete_outline_rounded,
                          label: 'Delete Account',
                          isDanger: true,
                          onTap: () => Get.toNamed('/account-deletion'),
                        ),
                        _ProfileMenuItem(
                          icon: Icons.logout_rounded,
                          label: 'Logout',
                          onTap: () async {
                            if (await confirmLogout(context)) auth.logOut();
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _ProfileMenuGroup extends StatelessWidget {
  final String title;
  final List<_ProfileMenuItem> items;

  const _ProfileMenuGroup({
    required this.title,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: TruAgainUI.cardDecoration(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 8.h),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 11.sp,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
                color: TruAgainUI.textSecondary,
              ),
            ),
          ),
          ...List.generate(items.length, (index) {
            final item = items[index];
            return Column(
              children: [
                Divider(height: 1, color: TruAgainUI.border),
                ListTile(
                  onTap: item.onTap,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16.w,
                    vertical: 2.h,
                  ),
                  leading: Container(
                    width: 36.w,
                    height: 36.w,
                    decoration: BoxDecoration(
                      color: item.isDanger
                          ? TruAgainUI.dangerBg
                          : TruAgainUI.blueBg,
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Icon(
                      item.icon,
                      size: 18.sp,
                      color: item.isDanger
                          ? TruAgainUI.danger
                          : AppColors.primaryButtonColor,
                    ),
                  ),
                  title: Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: item.isDanger
                          ? TruAgainUI.danger
                          : TruAgainUI.textPrimary,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 20.sp,
                    color: item.isDanger
                        ? TruAgainUI.danger
                        : TruAgainUI.textSecondary,
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }
}

class _ProfileMenuItem {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDanger;

  const _ProfileMenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDanger = false,
  });
}
