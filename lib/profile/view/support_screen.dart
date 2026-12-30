import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/business_info.dart';
import 'package:truagain/constants/colors.dart';
import 'package:url_launcher/url_launcher.dart';

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  Future<void> _launchEmail(BuildContext context) async {
    final Uri emailLaunchUri = Uri(
      scheme: 'mailto',
      path: kSupportEmail,
      query: _encodeQueryParameters({
        'subject': 'Support Request - TruAgain App',
      }),
    );

    if (await canLaunchUrl(emailLaunchUri)) {
      await launchUrl(emailLaunchUri);
    } else if (context.mounted) {
      showTruAgainSnack(
        context,
        'Could not launch email client.',
        isError: true,
      );
    }
  }

  Future<void> _launchPhone(BuildContext context) async {
    final Uri phoneLaunchUri = Uri(
      scheme: 'tel',
      path: kSupportPhone,
    );

    if (await canLaunchUrl(phoneLaunchUri)) {
      await launchUrl(phoneLaunchUri);
    } else if (context.mounted) {
      showTruAgainSnack(
        context,
        'Could not launch phone app.',
        isError: true,
      );
    }
  }

  String? _encodeQueryParameters(Map<String, String> params) {
    return params.entries
        .map((e) =>
            '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
        .join('&');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: const TruAgainAppBar(
        title: 'Support',
        backgroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TruAgainNavyBanner(
              eyebrowIcon: Icons.support_agent_outlined,
              eyebrowText: 'MEMBER SUPPORT',
              title: "We're Here to Help",
              subtitle:
                  'Reach out to our team or browse answers to common account and billing questions.',
            ),
            SizedBox(height: 16.h),
            Text(
              'Contact Methods',
              style: TextStyle(
                fontSize: 15.5.sp,
                fontWeight: FontWeight.w800,
                color: TruAgainUI.textPrimary,
              ),
            ),
            SizedBox(height: 10.h),
            _SupportContactCard(
              icon: Icons.email_outlined,
              title: 'Email Support',
              description: kSupportEmail,
              onTap: () => _launchEmail(context),
            ),
            SizedBox(height: 10.h),
            _SupportContactCard(
              icon: Icons.phone_outlined,
              title: 'Phone Support',
              description: kSupportPhoneLabel,
              iconBg: TruAgainUI.goldBg,
              iconColor: TruAgainUI.goldText,
              onTap: () => _launchPhone(context),
            ),
            SizedBox(height: 20.h),
            Text(
              'Frequently Asked Questions',
              style: TextStyle(
                fontSize: 15.5.sp,
                fontWeight: FontWeight.w800,
                color: TruAgainUI.textPrimary,
              ),
            ),
            SizedBox(height: 10.h),
            Container(
              width: double.infinity,
              decoration: TruAgainUI.cardDecoration(radius: 16),
              child: const Column(
                children: [
                  _SupportFaqItem(
                    question: 'How do I update my profile information?',
                    answer:
                        'Open the Profile tab and tap Edit Profile to update your legal name, residential address, DOB, gender, or SSN.',
                  ),
                  Divider(height: 1, color: TruAgainUI.border),
                  _SupportFaqItem(
                    question: 'How can I reset my password?',
                    answer:
                        'Use Change Password right on your Profile hub, or tap Forgot Password on the email login screen.',
                  ),
                  Divider(height: 1, color: TruAgainUI.border),
                  _SupportFaqItem(
                    question: 'Can I change my email address?',
                    answer:
                        'Your primary sign-in email is linked to your verified account credentials. Contact support if you need help migrating.',
                  ),
                  Divider(height: 1, color: TruAgainUI.border),
                  _SupportFaqItem(
                    question: 'How do I cancel my subscription?',
                    answer:
                        'Go to Profile → Subscriptions and tap Cancel Subscription to stop recurring billing.',
                  ),
                ],
              ),
            ),
            SizedBox(height: 18.h),
            Center(
              child: Text(
                'Support Hours: Monday–Friday, 9:00 AM–5:00 PM EST',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.sp,
                  color: TruAgainUI.textSecondary,
                ),
              ),
            ),
            SizedBox(height: 20.h),
          ],
        ),
      ),
    );
  }
}

class _SupportContactCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final Color? iconBg;
  final Color? iconColor;
  final VoidCallback onTap;

  const _SupportContactCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
    this.iconBg,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14.r),
        child: Ink(
          padding: EdgeInsets.all(14.w),
          decoration: TruAgainUI.cardDecoration(radius: 14),
          child: Row(
            children: [
              Container(
                width: 42.w,
                height: 42.w,
                decoration: BoxDecoration(
                  color: iconBg ?? TruAgainUI.blueBg,
                  borderRadius: BorderRadius.circular(11.r),
                ),
                child: Icon(
                  icon,
                  size: 20.sp,
                  color: iconColor ?? AppColors.primaryButtonColor,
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
                        color: TruAgainUI.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 12.5.sp,
                        color: TruAgainUI.textSecondary,
                      ),
                    ),
                  ],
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
    );
  }
}

class _SupportFaqItem extends StatelessWidget {
  final String question;
  final String answer;

  const _SupportFaqItem({
    required this.question,
    required this.answer,
  });

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 2.h),
        childrenPadding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 14.h),
        iconColor: AppColors.primaryButtonColor,
        collapsedIconColor: TruAgainUI.textSecondary,
        title: Text(
          question,
          style: TextStyle(
            fontSize: 13.5.sp,
            fontWeight: FontWeight.w700,
            color: TruAgainUI.textPrimary,
          ),
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              answer,
              style: TextStyle(
                fontSize: 12.5.sp,
                color: TruAgainUI.textSecondary,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
