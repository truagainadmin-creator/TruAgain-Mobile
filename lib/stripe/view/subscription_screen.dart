import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/profile/controller/profile_controller.dart';
import 'package:truagain/stripe/view/new_subscription_screen.dart';

class MembershipScreen extends StatefulWidget {
  const MembershipScreen({super.key});

  @override
  State<MembershipScreen> createState() => _MembershipScreenState();
}

class _MembershipScreenState extends State<MembershipScreen> {
  final ProfileController profileController = Get.isRegistered<ProfileController>()
      ? Get.find<ProfileController>()
      : Get.put(ProfileController());

  bool _isCancelling = false;

  static const List<({String title, String body})> _includedFeatures = [
    (
      title: 'Courses & Ebooks',
      body:
          'Learn how to dispute negative items legally, understand Metro 2 and FCRA regulations, and structure a six-figure credit or funding business from the ground up.',
    ),
    (
      title: 'AI-Powered Dispute System',
      body:
          'Upload your credit reports, select the accounts you want to dispute, and auto-generate legally formatted dispute letters backed by Metro 2 codes, FCRA laws, and court cases.',
    ),
    (
      title: 'Smart Uploads & Tracking',
      body:
          'Upload your credit reports, mark inaccurate or negative accounts, and track the entire dispute process with PostGrid & USPS delivery history.',
    ),
    (
      title: 'FratHouse Community',
      body:
          'A private space where members post results, ask questions, network, and share winning strategies for accountability and momentum.',
    ),
    (
      title: 'Referral Program',
      body:
          'Earn cash by referring others. Track invites, qualified payouts, and your referral link right from your dashboard.',
    ),
  ];

  void _showChoosePlanModal() {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black54,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          insetPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18.r),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TruAgainSheetHeader(
                eyebrowIcon: Icons.credit_card_outlined,
                eyebrowText: 'TRUAGAIN MEMBERSHIP',
                title: 'Select Payment Plan',
                subtitle: 'Choose a billing cycle to continue to checkout.',
                onClose: () => Navigator.of(dialogContext).pop(),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 18.h),
                child: Column(
                  children: [
                    _PlanOptionTile(
                      title: 'Annual',
                      subtitle: 'Billed per annual',
                      price: '\$870',
                      badge: 'Best Value',
                      onTap: () {
                        Navigator.of(dialogContext).pop();
                        Get.to(
                          () => const NewSubscriptionScreen(
                            planDescription: 'Annual Payment Including Courses',
                            planAmount: 870.0,
                            isAnnual: true,
                          ),
                        );
                      },
                    ),
                    SizedBox(height: 10.h),
                    _PlanOptionTile(
                      title: 'Month',
                      subtitle: 'Billed per month',
                      price: '\$97',
                      onTap: () {
                        Navigator.of(dialogContext).pop();
                        Get.to(
                          () => const NewSubscriptionScreen(
                            planDescription: 'Monthly Payment',
                            planAmount: 97.0,
                            isAnnual: false,
                          ),
                        );
                      },
                    ),
                    SizedBox(height: 14.h),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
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
        );
      },
    );
  }

  Future<void> _confirmCancelSubscription() async {
    final bool confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogCtx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16.r),
            ),
            title: Text(
              'Cancel Subscription?',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: TruAgainUI.textPrimary,
              ),
            ),
            content: const Text(
              'Are you sure you want to cancel your active TruAgain membership? You can resubscribe at any time.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(false),
                child: const Text('Keep Membership'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(true),
                style: TextButton.styleFrom(foregroundColor: TruAgainUI.danger),
                child: const Text('Cancel Plan'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed) return;
    setState(() => _isCancelling = true);
    try {
      await profileController.cancelSubscription();
      if (mounted) {
        showTruAgainSnack(
          context,
          'Subscription cancellation requested.',
          isSuccess: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: const TruAgainAppBar(
        title: 'Subscriptions',
        backgroundColor: Colors.white,
      ),
      body: Obx(() {
        final user = profileController.userModel.value;
        final bool isSubscribed = user?.isSubscribed == true;

        return SingleChildScrollView(
          padding: EdgeInsets.all(16.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TruAgainNavyBanner(
                eyebrowIcon: Icons.auto_awesome_rounded,
                eyebrowText: 'MEMBERSHIP & BILLING',
                title: 'All-Inclusive Package',
                subtitle:
                    'Everything you need — courses, ebooks, AI dispute automation, USPS tracking, and community access.',
                trailing: isSubscribed
                    ? TruAgainBadgeChip.success(
                        'Active Member',
                        icon: Icons.verified_rounded,
                      )
                    : null,
              ),
              SizedBox(height: 16.h),
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(18.w),
                decoration: TruAgainUI.cardDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "What's Included",
                                style: TextStyle(
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.w800,
                                  color: TruAgainUI.textPrimary,
                                ),
                              ),
                              SizedBox(height: 3.h),
                              Text(
                                'Full platform access — cancel anytime',
                                style: TextStyle(
                                  fontSize: 12.5.sp,
                                  color: TruAgainUI.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12.h),
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 8.h,
                      children: const [
                        _PricePill(amount: '\$870', period: '/Annual'),
                        _PricePill(amount: '\$97', period: '/Month'),
                      ],
                    ),
                    SizedBox(height: 16.h),
                    Divider(height: 1, color: TruAgainUI.border),
                    SizedBox(height: 16.h),
                    ..._includedFeatures.map(
                      (item) => Padding(
                        padding: EdgeInsets.only(bottom: 14.h),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 24.w,
                              height: 24.w,
                              margin: EdgeInsets.only(top: 1.h),
                              decoration: const BoxDecoration(
                                color: TruAgainUI.blueBg,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.check_rounded,
                                size: 14.sp,
                                color: AppColors.primaryButtonColor,
                              ),
                            ),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      fontWeight: FontWeight.w700,
                                      color: TruAgainUI.textPrimary,
                                    ),
                                  ),
                                  SizedBox(height: 3.h),
                                  Text(
                                    item.body,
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
                    Divider(height: 1, color: TruAgainUI.border),
                    SizedBox(height: 14.h),
                    Text(
                      'Includes full access to courses, ebooks, dispute automation, USPS tracking, and Frat House community.',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: TruAgainUI.textSecondary,
                        height: 1.35,
                      ),
                    ),
                    SizedBox(height: 14.h),
                    if (!isSubscribed)
                      TruAgainPrimaryButton(
                        label: 'Choose Plan',
                        icon: Icons.credit_card_outlined,
                        onPressed: _showChoosePlanModal,
                      )
                    else ...[
                      TruAgainPrimaryButton(
                        label: 'Switch / Renew Plan',
                        icon: Icons.autorenew_rounded,
                        onPressed: _showChoosePlanModal,
                      ),
                      SizedBox(height: 10.h),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed:
                              _isCancelling ? null : _confirmCancelSubscription,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: TruAgainUI.danger,
                            side: const BorderSide(color: TruAgainUI.dangerBorder),
                            padding: EdgeInsets.symmetric(vertical: 13.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                          ),
                          child: _isCancelling
                              ? SizedBox(
                                  width: 18.w,
                                  height: 18.w,
                                  child: const CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: TruAgainUI.danger,
                                  ),
                                )
                              : Text(
                                  'Cancel Subscription',
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ],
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

class _PricePill extends StatelessWidget {
  final String amount;
  final String period;

  const _PricePill({required this.amount, required this.period});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
      decoration: BoxDecoration(
        color: TruAgainUI.surfaceSoft,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: TruAgainUI.border),
      ),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: amount,
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.w800,
                color: TruAgainUI.textPrimary,
              ),
            ),
            TextSpan(
              text: period,
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w500,
                color: TruAgainUI.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanOptionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String price;
  final String? badge;
  final VoidCallback onTap;

  const _PlanOptionTile({
    required this.title,
    required this.subtitle,
    required this.price,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14.r),
        child: Ink(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: TruAgainUI.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w700,
                            color: TruAgainUI.textPrimary,
                          ),
                        ),
                        if (badge != null) ...[
                          SizedBox(width: 8.w),
                          TruAgainBadgeChip.gold(badge!),
                        ],
                      ],
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: TruAgainUI.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                price,
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryButtonColor,
                ),
              ),
              SizedBox(width: 4.w),
              Icon(
                Icons.chevron_right_rounded,
                size: 20.sp,
                color: AppColors.primaryButtonColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
