import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';

class TermsOfService extends StatefulWidget {
  const TermsOfService({super.key});

  @override
  State<TermsOfService> createState() => _TermsOfServiceState();
}

class _TermsOfServiceState extends State<TermsOfService> {
  bool isHumanFriendly = true;

  Widget _buildHumanFriendlyContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Effective Date: June 24, 2024',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15.sp,
            color: TruAgainUI.textPrimary,
          ),
        ),
        SizedBox(height: 10.h),
        Text(
          'Welcome to TruAgain. By creating an account or accessing our tools, courses, and dispute generation workflow, you agree to use the platform lawfully and provide accurate personal information.',
          style: TextStyle(
            height: 1.5,
            fontSize: 13.5.sp,
            color: TruAgainUI.textBody,
          ),
        ),
        SizedBox(height: 18.h),
        Text(
          'Personal Information',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15.sp,
            color: TruAgainUI.textPrimary,
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          'We may collect the following personal information when you use our app:\n\n'
          '• Identification Information: Name, email address, phone number, and other contact details.\n'
          '• Credit Information: Credit reports and scores retrieved from Equifax, Experian, and TransUnion.\n'
          '• Account Information: Login credentials, user preferences, and profile settings.\n'
          '• Financial Information: Credit card or payment information for any in-app purchases.',
          style: TextStyle(
            height: 1.55,
            fontSize: 13.5.sp,
            color: TruAgainUI.textBody,
          ),
        ),
        SizedBox(height: 18.h),
        Text(
          'Membership & Responsibilities',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15.sp,
            color: TruAgainUI.textPrimary,
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          'To keep TruAgain safe and reliable for all members:\n\n'
          '• Keep your account credentials secure and avoid sharing private access links.\n'
          '• Review generated dispute letters carefully before submitting them to credit bureaus.\n'
          '• Respect Frat House community guidelines and refrain from posting harmful or misleading content.',
          style: TextStyle(
            height: 1.55,
            fontSize: 13.5.sp,
            color: TruAgainUI.textBody,
          ),
        ),
      ],
    );
  }

  Widget _buildLegalContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'TERMS AND CONDITIONS',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 16.sp,
            color: TruAgainUI.textPrimary,
          ),
        ),
        SizedBox(height: 6.h),
        Text(
          'Last Updated: June 24, 2024',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13.sp,
            color: TruAgainUI.textSecondary,
          ),
        ),
        SizedBox(height: 16.h),
        Text(
          '1. INTRODUCTION',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14.sp,
            color: TruAgainUI.textPrimary,
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          'By downloading, installing, or using the "TruAgain" mobile application ("App"), you ("User") agree to be bound by these Terms of Service ("Terms"). If you do not agree to these Terms, you must not use the App.',
          style: TextStyle(
            height: 1.55,
            fontSize: 13.5.sp,
            color: TruAgainUI.textBody,
          ),
        ),
        SizedBox(height: 16.h),
        Text(
          '2. INFORMATION WE COLLECT',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14.sp,
            color: TruAgainUI.textPrimary,
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          'We collect several types of information from and about users of our App, including information:\n\n'
          '• By which you may be personally identified, such as name, email address, telephone number, or any other identifier by which you may be contacted online or offline ("personal information");\n'
          '• Financial information including credit reports, credit scores, and payment information;\n'
          '• About your internet connection, the equipment you use to access our App, and usage details.',
          style: TextStyle(
            height: 1.55,
            fontSize: 13.5.sp,
            color: TruAgainUI.textBody,
          ),
        ),
        SizedBox(height: 16.h),
        Text(
          '3. LEGAL BASIS FOR PROCESSING',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14.sp,
            color: TruAgainUI.textPrimary,
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          'We process your personal information based on:\n\n'
          '• Your consent;\n'
          '• The necessity to perform our contractual obligations;\n'
          '• Compliance with our legal obligations;\n'
          '• Our legitimate interests, provided these do not override your fundamental rights and freedoms.',
          style: TextStyle(
            height: 1.55,
            fontSize: 13.5.sp,
            color: TruAgainUI.textBody,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: const TruAgainAppBar(
        title: 'Terms & Conditions',
        backgroundColor: Colors.white,
      ),
      body: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Terms & Conditions',
              style: TextStyle(
                fontSize: 20.sp,
                fontWeight: FontWeight.w800,
                color: TruAgainUI.textPrimary,
              ),
            ),
            SizedBox(height: 12.h),
            Center(
              child: Container(
                padding: EdgeInsets.all(4.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: TruAgainUI.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _TermsModePill(
                      label: 'HUMAN-FRIENDLY',
                      selected: isHumanFriendly,
                      onTap: () => setState(() => isHumanFriendly = true),
                    ),
                    _TermsModePill(
                      label: 'FULL LEGAL NOTICE',
                      selected: !isHumanFriendly,
                      onTap: () => setState(() => isHumanFriendly = false),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 16.h),
            Expanded(
              child: SingleChildScrollView(
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(18.w),
                  decoration: TruAgainUI.cardDecoration(),
                  child: isHumanFriendly
                      ? _buildHumanFriendlyContent()
                      : _buildLegalContent(),
                ),
              ),
            ),
            SizedBox(height: 12.h),
            Text(
              'Last updated on June 24, 2024',
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                color: TruAgainUI.textPrimary,
              ),
            ),
            SizedBox(height: 8.h),
          ],
        ),
      ),
    );
  }
}

class _TermsModePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TermsModePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 9.h),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryButtonColor : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.primaryButtonColor,
            fontSize: 11.5.sp,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }
}
