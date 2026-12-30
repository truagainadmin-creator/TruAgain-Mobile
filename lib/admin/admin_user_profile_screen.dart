import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:truagain/admin/widgets/admin_ui_components.dart';
import 'package:truagain/auth/model/User_model.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/profile/services/private_identity_service.dart';

class AdminUserProfileScreen extends StatefulWidget {
  final UserModel user;

  const AdminUserProfileScreen({
    super.key,
    required this.user,
  });

  @override
  State<AdminUserProfileScreen> createState() => _AdminUserProfileScreenState();
}

class _AdminUserProfileScreenState extends State<AdminUserProfileScreen> {
  late final Future<String?> _savedSSN =
      PrivateIdentityService.loadSSN(widget.user.id);

  UserModel get user => widget.user;

  String _subscriptionLabel() {
    switch (user.subscriptionType) {
      case 'years':
        return 'YEARS';
      case 'months':
        return 'MONTHS';
      default:
        return 'FREE';
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isPaid = user.subscriptionType == 'years' ||
        user.subscriptionType == 'months' ||
        user.isSubscribed;
    final String phoneText = user.phoneNumber.trim().isNotEmpty
        ? (user.phoneCode.isNotEmpty &&
                !user.phoneNumber.startsWith('+')
            ? '${user.phoneCode}${user.phoneNumber}'
            : user.phoneNumber)
        : '';

    return Scaffold(
      backgroundColor: AdminDesign.pageBg,
      appBar: const TruAgainAppBar(
        title: 'Member Profile',
        showBottomDivider: true,
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              color: AdminDesign.navy,
              padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 20.h),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TruAgainUserAvatar(
                    imageUrl: user.userAvatar,
                    name: user.displayName,
                    radius: 28,
                    fallbackBgColor: AdminDesign.blue,
                    fallbackTextColor: Colors.white,
                  ),
                  SizedBox(width: 14.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6.w,
                          runSpacing: 4.h,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.verified_user_outlined,
                                  size: 13.sp,
                                  color: AdminDesign.gold,
                                ),
                                SizedBox(width: 4.w),
                                Text(
                                  'MEMBER PROFILE',
                                  style: TextStyle(
                                    fontSize: 10.5.sp,
                                    fontWeight: FontWeight.w700,
                                    color: AdminDesign.gold,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 8.w,
                                vertical: 2.5.h,
                              ),
                              decoration: BoxDecoration(
                                color: isPaid
                                    ? const Color(0xFF065F46)
                                    : Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999.r),
                              ),
                              child: Text(
                                isPaid
                                    ? 'ACTIVE SUBSCRIPTION'
                                    : 'NOT SUBSCRIBED',
                                style: TextStyle(
                                  fontSize: 9.5.sp,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            if (isPaid)
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8.w,
                                  vertical: 2.5.h,
                                ),
                                decoration: BoxDecoration(
                                  color: AdminDesign.gold.withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(999.r),
                                  border: Border.all(
                                    color: AdminDesign.gold.withValues(alpha: 0.6),
                                  ),
                                ),
                                child: Text(
                                  _subscriptionLabel(),
                                  style: TextStyle(
                                    fontSize: 9.5.sp,
                                    fontWeight: FontWeight.w700,
                                    color: AdminDesign.gold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          user.displayName,
                          style: TextStyle(
                            fontSize: 20.sp,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(height: 5.h),
                        if (user.email.isNotEmpty)
                          Row(
                            children: [
                              Icon(
                                Icons.mail_outline_rounded,
                                size: 13.sp,
                                color: AdminDesign.gold,
                              ),
                              SizedBox(width: 6.w),
                              Expanded(
                                child: Text(
                                  user.email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5.sp,
                                    color: Colors.white.withValues(alpha: 0.85),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        if (phoneText.isNotEmpty) ...[
                          SizedBox(height: 3.h),
                          Row(
                            children: [
                              Icon(
                                Icons.phone_outlined,
                                size: 13.sp,
                                color: AdminDesign.gold,
                              ),
                              SizedBox(width: 6.w),
                              Text(
                                phoneText,
                                style: TextStyle(
                                  fontSize: 12.5.sp,
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Column(
                children: [
                  _SectionCard(
                    icon: Icons.person_outline_rounded,
                    iconBg: AdminDesign.blueBg,
                    iconColor: AdminDesign.blue,
                    title: 'Personal & Contact Information',
                    subtitle: 'Identity and contact details on file for this member.',
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _InfoTile(
                                label: 'Full Name',
                                value: user.name,
                              ),
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: _InfoTile(
                                label: 'Email Address',
                                value: user.email,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 10.h),
                        Row(
                          children: [
                            Expanded(
                              child: _InfoTile(
                                label: 'Phone Number',
                                value: phoneText,
                              ),
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: _InfoTile(
                                label: 'Date of Birth',
                                value: user.dateOfBirth,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 10.h),
                        Row(
                          children: [
                            Expanded(
                              child: _InfoTile(
                                label: 'Gender',
                                value: user.gender,
                              ),
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: FutureBuilder<String?>(
                                future: _savedSSN,
                                builder: (context, snapshot) => _InfoTile(
                                  label: 'Social Security Number',
                                  value: snapshot.data ?? user.SSN,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 14.h),
                  _SectionCard(
                    icon: Icons.location_on_outlined,
                    iconBg: AdminDesign.goldBg,
                    iconColor: AdminDesign.goldText,
                    title: 'Residential Address',
                    subtitle: 'Mailing and bureau correspondence location.',
                    child: _InfoTile(
                      label: 'Street / Full Address',
                      value: user.address,
                    ),
                  ),
                  SizedBox(height: 14.h),
                  _SectionCard(
                    icon: Icons.credit_card_outlined,
                    iconBg: AdminDesign.mutedSurface,
                    iconColor: AdminDesign.navy,
                    title: 'Membership & Account',
                    subtitle: 'Subscription status and platform identifiers.',
                    child: Column(
                      children: [
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(14.w),
                          decoration: BoxDecoration(
                            color: isPaid
                                ? TruAgainUI.successBg
                                : AdminDesign.pageBg,
                            borderRadius: BorderRadius.circular(12.r),
                            border: Border.all(
                              color: isPaid
                                  ? TruAgainUI.successBorder
                                  : AdminDesign.cardBorder,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'CURRENT SUBSCRIPTION',
                                    style: TextStyle(
                                      fontSize: 10.sp,
                                      fontWeight: FontWeight.w700,
                                      color: AdminDesign.mutedText,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                  SizedBox(height: 4.h),
                                  Text(
                                    isPaid ? 'Active Member' : 'Free Account',
                                    style: TextStyle(
                                      fontSize: 15.sp,
                                      fontWeight: FontWeight.w700,
                                      color: isPaid
                                          ? TruAgainUI.successText
                                          : AdminDesign.navy,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 10.w,
                                  vertical: 5.h,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8.r),
                                  border: Border.all(
                                    color: AdminDesign.cardBorder,
                                  ),
                                ),
                                child: Text(
                                  _subscriptionLabel(),
                                  style: TextStyle(
                                    fontSize: 11.5.sp,
                                    fontWeight: FontWeight.w700,
                                    color: AdminDesign.navy,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 10.h),
                        Row(
                          children: [
                            Expanded(
                              child: _InfoTile(
                                label: 'Subscription Status',
                                value: isPaid ? 'ACTIVE' : 'INACTIVE',
                              ),
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: _InfoTile(
                                label: 'Books Purchased',
                                value: '${user.booksPurchased.length}',
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 10.h),
                        Row(
                          children: [
                            Expanded(
                              child: _InfoTile(
                                label: 'Referred By',
                                value: user.referredBy ?? '',
                              ),
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: _InfoTile(
                                label: 'Last Active',
                                value: user.lastActiveAt != null
                                    ? DateFormat('MMM dd, yyyy')
                                        .format(user.lastActiveAt!)
                                    : '',
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 10.h),
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(
                            horizontal: 12.w,
                            vertical: 10.h,
                          ),
                          decoration: BoxDecoration(
                            color: AdminDesign.pageBg,
                            borderRadius: BorderRadius.circular(10.r),
                            border: Border.all(color: AdminDesign.cardBorder),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'USER ID',
                                      style: TextStyle(
                                        fontSize: 10.sp,
                                        fontWeight: FontWeight.w700,
                                        color: AdminDesign.mutedText,
                                        letterSpacing: 0.7,
                                      ),
                                    ),
                                    SizedBox(height: 3.h),
                                    Text(
                                      user.id.isNotEmpty ? user.id : 'N/A',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5.sp,
                                        fontWeight: FontWeight.w600,
                                        color: AdminDesign.navy,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (user.id.isNotEmpty)
                                OutlinedButton.icon(
                                  onPressed: () {
                                    Clipboard.setData(
                                      ClipboardData(text: user.id),
                                    );
                                    showAdminSnack(
                                      context,
                                      'User ID copied to clipboard',
                                      isSuccess: true,
                                    );
                                  },
                                  icon: Icon(
                                    Icons.copy_rounded,
                                    size: 14.sp,
                                    color: AdminDesign.navy,
                                  ),
                                  label: Text(
                                    'Copy',
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.w600,
                                      color: AdminDesign.navy,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    side: const BorderSide(
                                      color: AdminDesign.cardBorder,
                                    ),
                                    minimumSize: Size.zero,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 10.w,
                                      vertical: 6.h,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8.r),
                                    ),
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
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget child;

  const _SectionCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: AdminDesign.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36.w,
                height: 36.w,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(icon, size: 19.sp, color: iconColor),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w700,
                        color: AdminDesign.navy,
                      ),
                    ),
                    SizedBox(height: 1.h),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        color: AdminDesign.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          child,
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final String label;
  final String value;

  const _InfoTile({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasValue = value.trim().isNotEmpty;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: AdminDesign.pageBg,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: AdminDesign.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.sp,
              fontWeight: FontWeight.w700,
              color: AdminDesign.mutedText,
              letterSpacing: 0.65,
            ),
          ),
          SizedBox(height: 3.h),
          Text(
            hasValue ? value : 'Not provided',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: hasValue ? FontWeight.w600 : FontWeight.w400,
              fontStyle: hasValue ? FontStyle.normal : FontStyle.italic,
              color: hasValue ? AdminDesign.navy : AdminDesign.mutedText,
            ),
          ),
        ],
      ),
    );
  }
}
