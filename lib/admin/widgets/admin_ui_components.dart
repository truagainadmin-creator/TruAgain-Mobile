import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:truagain/common/tru_again_network_image.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/admin/admin_referral_screen.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/auth/view/login_phone.dart';

/// Shared design tokens and reusable mobile-first components for the TruAgain
/// Admin Console, aligned with the TruAgain web design system.
class AdminDesign {
  AdminDesign._();

  static const Color pageBg = Color(0xFFF8FAFC);
  static const Color mutedSurface = Color(0xFFF1F5F9);
  static const Color cardBorder = Color(0xFFE2E8F0);
  static const Color navy = AppColors.trustNavy;
  static const Color blue = AppColors.confidenceBlue;
  static const Color skyBlue = Color(0xFF397FF0);
  static const Color gold = AppColors.achievementGold;
  static const Color goldText = Color(0xFF9A710F);
  static const Color goldBg = Color(0x26D9A21B);
  static const Color blueBg = Color(0x1A0754C7);
  static const Color slateText = Color(0xFF475569);
  static const Color mutedText = Color(0xFF64748B);
  static const Color approvedPillGreen = Color(0xFF22C55E);

  static BoxDecoration cardDecoration({
    Color color = Colors.white,
    Color borderColor = cardBorder,
    double radius = 16,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius.r),
      border: Border.all(color: borderColor, width: 1),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0A09234B),
          blurRadius: 8,
          offset: Offset(0, 2),
        ),
      ],
    );
  }
}

/// Top white navigation bar matching the TruAgain mobile header.
class TruAgainAdminTopBar extends StatelessWidget
    implements PreferredSizeWidget {
  final bool showBackButton;
  final VoidCallback? onBackPressed;
  final List<Widget>? trailingActions;
  final String? titleLabel;

  const TruAgainAdminTopBar({
    super.key,
    this.showBackButton = false,
    this.onBackPressed,
    this.trailingActions,
    this.titleLabel,
  });

  @override
  Size get preferredSize => Size.fromHeight(54.h);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      automaticallyImplyLeading: false,
      centerTitle: false,
      titleSpacing: showBackButton ? 8.w : 16.w,
      leadingWidth: showBackButton ? 64.w : null,
      leading: showBackButton
          ? Padding(
              padding: EdgeInsets.only(left: 16.w, top: 6.h, bottom: 6.h),
              child: TruAgainBackButton(onPressed: onBackPressed),
            )
          : null,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/brand/TruAgain_Primary_Color.png',
            height: 28.h,
            fit: BoxFit.contain,
          ),
          if (titleLabel != null) ...[
            SizedBox(width: 8.w),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
              decoration: BoxDecoration(
                color: AdminDesign.mutedSurface,
                borderRadius: BorderRadius.circular(999.r),
              ),
              child: Text(
                titleLabel!,
                style: TextStyle(
                  fontSize: 10.5.sp,
                  fontWeight: FontWeight.w700,
                  color: AdminDesign.navy,
                ),
              ),
            ),
          ],
        ],
      ),
      actions: trailingActions ??
          [
            Builder(
              builder: (scaffoldCtx) => IconButton(
                tooltip: 'Open Menu',
                icon: Icon(
                  Icons.menu_rounded,
                  color: AdminDesign.navy,
                  size: 25.sp,
                ),
                onPressed: () {
                  Scaffold.of(scaffoldCtx).openEndDrawer();
                },
              ),
            ),
            SizedBox(width: 6.w),
          ],
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(
          height: 1,
          thickness: 1,
          color: AdminDesign.cardBorder,
        ),
      ),
    );
  }
}

/// Compact mobile-proportioned Trust Navy header strip used across Admin views.
class TruAgainAdminHeroBanner extends StatelessWidget {
  final IconData eyebrowIcon;
  final String eyebrowText;
  final String title;
  final String subtitle;
  final Widget? bottomContent;
  final Widget? trailing;

  const TruAgainAdminHeroBanner({
    super.key,
    required this.eyebrowIcon,
    required this.eyebrowText,
    required this.title,
    required this.subtitle,
    this.bottomContent,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AdminDesign.navy,
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 15.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          eyebrowIcon,
                          size: 13.sp,
                          color: AdminDesign.gold,
                        ),
                        SizedBox(width: 5.w),
                        Expanded(
                          child: Text(
                            eyebrowText.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5.sp,
                              fontWeight: FontWeight.w700,
                              color: AdminDesign.gold,
                              letterSpacing: 0.85,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: -0.35,
                        height: 1.18,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                SizedBox(width: 10.w),
                trailing!,
              ],
            ],
          ),
          if (subtitle.isNotEmpty) ...[
            SizedBox(height: 4.h),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 12.5.sp,
                fontWeight: FontWeight.w400,
                color: Colors.white.withValues(alpha: 0.80),
                height: 1.35,
              ),
            ),
          ],
          if (bottomContent != null) ...[
            SizedBox(height: 12.h),
            bottomContent!,
          ],
        ],
      ),
    );
  }
}

/// Trust Navy top header used inside dialogs and bottom-sheet modals.
class TruAgainModalHeader extends StatelessWidget {
  final IconData eyebrowIcon;
  final String eyebrowText;
  final String title;
  final String? subtitle;
  final VoidCallback? onClose;

  const TruAgainModalHeader({
    super.key,
    required this.eyebrowIcon,
    required this.eyebrowText,
    required this.title,
    this.subtitle,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AdminDesign.navy,
      padding: EdgeInsets.fromLTRB(18.w, 16.h, 12.w, 16.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(eyebrowIcon, size: 13.5.sp, color: AdminDesign.gold),
                    SizedBox(width: 6.w),
                    Flexible(
                      child: Text(
                        eyebrowText.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w700,
                          color: AdminDesign.gold,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 5.h),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.2,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 12.5.sp,
                      color: Colors.white.withValues(alpha: 0.80),
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            onPressed: onClose ?? () => Navigator.of(context).pop(),
            icon: Icon(
              Icons.close_rounded,
              color: Colors.white.withValues(alpha: 0.85),
              size: 21.sp,
            ),
          ),
        ],
      ),
    );
  }
}

/// Uppercase field label matching the TruAgain admin form aesthetic.
class AdminFieldLabel extends StatelessWidget {
  final String text;

  const AdminFieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 6.h),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11.sp,
          fontWeight: FontWeight.w700,
          color: AdminDesign.mutedText,
          letterSpacing: 0.75,
        ),
      ),
    );
  }
}

/// Clean upload dropzone card used in Upload/Edit Book & Course pages.
class TruAgainUploadBox extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? selectedFileName;
  final VoidCallback onTap;
  final double? progress;

  const TruAgainUploadBox({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.selectedFileName,
    required this.onTap,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasFile =
        selectedFileName != null && selectedFileName!.trim().isNotEmpty;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12.r),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 18.h),
        decoration: BoxDecoration(
          color: hasFile ? AdminDesign.blueBg : AdminDesign.pageBg,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: hasFile ? AdminDesign.blue : TruAgainUI.borderStrong,
            width: 1.2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42.w,
              height: 42.w,
              decoration: BoxDecoration(
                color: AdminDesign.blueBg,
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Icon(
                icon,
                size: 21.sp,
                color: AdminDesign.blue,
              ),
            ),
            SizedBox(height: 10.h),
            Text(
              hasFile ? selectedFileName! : title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5.sp,
                fontWeight: FontWeight.w600,
                color: AdminDesign.navy,
              ),
            ),
            SizedBox(height: 3.h),
            Text(
              hasFile ? 'Tap to replace file' : subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5.sp,
                color: AdminDesign.mutedText,
              ),
            ),
            if (progress != null && progress! > 0) ...[
              SizedBox(height: 10.h),
              ClipRRect(
                borderRadius: BorderRadius.circular(999.r),
                child: LinearProgressIndicator(
                  value: (progress! / 100).clamp(0.0, 1.0),
                  minHeight: 6.h,
                  backgroundColor: AdminDesign.cardBorder,
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(AdminDesign.blue),
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                '${progress!.toInt()}%',
                style: TextStyle(
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w600,
                  color: AdminDesign.blue,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Pill segmented tab switcher matching the TruAgain tab rail.
class TruAgainSegmentedTabs extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool expand;

  const TruAgainSegmentedTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
    this.expand = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: AdminDesign.mutedSurface,
        borderRadius: BorderRadius.circular(11.r),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: List.generate(labels.length, (index) {
          final bool isSelected = index == selectedIndex;
          final child = GestureDetector(
            onTap: () => onSelected(index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: EdgeInsets.symmetric(
                horizontal: expand ? 8.w : 14.w,
                vertical: 8.h,
              ),
              decoration: BoxDecoration(
                color: isSelected ? AdminDesign.blue : Colors.transparent,
                borderRadius: BorderRadius.circular(8.r),
                boxShadow: isSelected
                    ? const [
                        BoxShadow(
                          color: Color(0x1F0754C7),
                          blurRadius: 4,
                          offset: Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
              alignment: Alignment.center,
              child: Text(
                labels[index],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5.sp,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? Colors.white : AdminDesign.slateText,
                ),
              ),
            ),
          );
          return expand ? Expanded(child: child) : child;
        }),
      ),
    );
  }
}

/// Safe circular user avatar that falls back cleanly to crisp initials.
class TruAgainUserAvatar extends StatelessWidget {
  final String? imageUrl;
  final String name;
  final double radius;
  final Color? fallbackBgColor;
  final Color? fallbackTextColor;

  const TruAgainUserAvatar({
    super.key,
    required this.imageUrl,
    required this.name,
    this.radius = 20,
    this.fallbackBgColor,
    this.fallbackTextColor,
  });

  String _initials(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'U';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim() ?? '';
    final r = radius.r;
    if (url.isEmpty ||
        !url.startsWith('http') ||
        url.contains('via.placeholder.com')) {
      return _buildFallback(r);
    }
    final int targetMemCacheWidth =
        (r * 2 * MediaQuery.devicePixelRatioOf(context)).round().clamp(48, 320);
    return ClipOval(
      child: TruAgainNetworkImage(
        imageUrl: url,
        width: r * 2,
        height: r * 2,
        fit: BoxFit.cover,
        memCacheWidth: targetMemCacheWidth,
        backgroundColor: fallbackBgColor ?? AdminDesign.mutedSurface,
        errorWidget: _buildFallback(r),
      ),
    );
  }

  Widget _buildFallback(double r) {
    return CircleAvatar(
      radius: r,
      backgroundColor: fallbackBgColor ?? AdminDesign.mutedSurface,
      child: Text(
        _initials(name),
        style: TextStyle(
          fontSize: (r * 0.68).clamp(11.0, 22.0),
          fontWeight: FontWeight.w700,
          color: fallbackTextColor ?? AdminDesign.navy,
        ),
      ),
    );
  }
}

/// Shared status pill badge matching the TruAgain status palette.
class TruAgainStatusBadge extends StatelessWidget {
  final String label;
  final Color bgColor;
  final Color borderColor;
  final Color textColor;
  final double fontSize;
  final EdgeInsetsGeometry? padding;

  const TruAgainStatusBadge({
    super.key,
    required this.label,
    required this.bgColor,
    required this.borderColor,
    required this.textColor,
    this.fontSize = 11,
    this.padding,
  });

  factory TruAgainStatusBadge.needsReview({String label = 'Needs Review'}) {
    return TruAgainStatusBadge(
      label: label,
      bgColor: AdminDesign.goldBg,
      borderColor: const Color(0x66D9A21B),
      textColor: AdminDesign.goldText,
    );
  }

  factory TruAgainStatusBadge.pending({String label = 'Pending'}) {
    return TruAgainStatusBadge(
      label: label,
      bgColor: AdminDesign.blueBg,
      borderColor: const Color(0xFFBFDBFE),
      textColor: AdminDesign.blue,
    );
  }

  factory TruAgainStatusBadge.approved({String label = 'Approved'}) {
    return TruAgainStatusBadge(
      label: label,
      bgColor: TruAgainUI.successBg,
      borderColor: TruAgainUI.successBorder,
      textColor: TruAgainUI.successText,
    );
  }

  factory TruAgainStatusBadge.rejected({String label = 'Rejected'}) {
    return TruAgainStatusBadge(
      label: label,
      bgColor: TruAgainUI.dangerBg,
      borderColor: const Color(0xFFFECACA),
      textColor: const Color(0xFFB91C1C),
    );
  }

  factory TruAgainStatusBadge.annual({String label = 'Annual'}) {
    return TruAgainStatusBadge(
      label: label,
      bgColor: AdminDesign.goldBg,
      borderColor: AdminDesign.gold,
      textColor: AdminDesign.goldText,
      fontSize: 11.5,
    );
  }

  factory TruAgainStatusBadge.monthly({String label = 'Monthly'}) {
    return TruAgainStatusBadge(
      label: label,
      bgColor: AdminDesign.blueBg,
      borderColor: AdminDesign.blue,
      textColor: AdminDesign.blue,
      fontSize: 11.5,
    );
  }

  factory TruAgainStatusBadge.neutral({String label = 'Not Subscribed'}) {
    return TruAgainStatusBadge(
      label: label,
      bgColor: AdminDesign.mutedSurface,
      borderColor: AdminDesign.cardBorder,
      textColor: AdminDesign.slateText,
      fontSize: 11.5,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ??
          EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: fontSize.sp,
          fontWeight: FontWeight.w600,
          color: textColor,
          height: 1.2,
        ),
      ),
    );
  }
}

/// Clean white bordered empty state card.
class TruAgainAdminEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const TruAgainAdminEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 34.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: AdminDesign.cardBorder, width: 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52.w,
            height: 52.w,
            decoration: const BoxDecoration(
              color: AdminDesign.blueBg,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 24.sp,
              color: AdminDesign.blue,
            ),
          ),
          SizedBox(height: 12.h),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15.5.sp,
              fontWeight: FontWeight.w700,
              color: AdminDesign.navy,
            ),
          ),
          SizedBox(height: 5.h),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5.sp,
              color: AdminDesign.mutedText,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared Admin navigation drawer aligned with the TruAgain sidebar.
class TruAgainAdminDrawer extends StatelessWidget {
  final int? activeTabIndex;
  final ValueChanged<int>? onSelectTab;
  final VoidCallback? onManageContent;
  final VoidCallback? onViewAllUsers;

  const TruAgainAdminDrawer({
    super.key,
    this.activeTabIndex,
    this.onSelectTab,
    this.onManageContent,
    this.onViewAllUsers,
  });

  Future<void> _handleLogout(BuildContext context) async {
    if (!await confirmLogout(context)) return;
    try {
      await FirebaseAuth.instance.signOut();
      Get.offAll(() => const LoginPhoneScreen());
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to log out. Please try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email ?? 'Admin Account';
    final name = (user?.displayName?.trim().isNotEmpty ?? false)
        ? user!.displayName!
        : 'TruAgain Admin';
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .map((part) => part[0].toUpperCase())
        .take(2)
        .join();
    final photoUrl = user?.photoURL;
    final hasPhoto = photoUrl != null && photoUrl.trim().isNotEmpty;

    return Drawer(
      width: 296.w,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top bar with brand logo & subtle close button
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 12.h, 12.w, 10.h),
              child: Row(
                children: [
                  Image.asset(
                    'assets/images/brand/TruAgain_Primary_Color.png',
                    height: 25.h,
                    fit: BoxFit.contain,
                  ),
                  SizedBox(width: 8.w),
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.5.h),
                    decoration: BoxDecoration(
                      color: AdminDesign.blueBg,
                      borderRadius: BorderRadius.circular(999.r),
                    ),
                    child: Text(
                      'ADMIN',
                      style: TextStyle(
                        fontSize: 9.5.sp,
                        fontWeight: FontWeight.w800,
                        color: AdminDesign.blue,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    borderRadius: BorderRadius.circular(999.r),
                    child: Container(
                      width: 32.w,
                      height: 32.w,
                      decoration: const BoxDecoration(
                        color: AdminDesign.mutedSurface,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        size: 18.sp,
                        color: AdminDesign.navy,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Executive Trust Navy profile card
            Container(
              margin: EdgeInsets.fromLTRB(14.w, 2.h, 14.w, 12.h),
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: AdminDesign.navy,
                borderRadius: BorderRadius.circular(14.r),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20.r,
                    backgroundColor: AdminDesign.blue,
                    backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
                    child: !hasPhoto
                        ? Text(
                            initials.isNotEmpty ? initials : 'TA',
                            style: TextStyle(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          )
                        : null,
                  ),
                  SizedBox(width: 11.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5.sp,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            SizedBox(width: 6.w),
                            Container(
                              width: 6.w,
                              height: 6.w,
                              decoration: const BoxDecoration(
                                color: AdminDesign.gold,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5.sp,
                            color: const Color(0xFFCBD5E1),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const Divider(height: 1, color: AdminDesign.cardBorder),

            // Scrollable navigation sections (never overflows)
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 12.h),
                children: [
                  if (onSelectTab != null) ...[
                    _sectionHeader('Console'),
                    _drawerItem(
                      context,
                      icon: Icons.dashboard_outlined,
                      label: 'Content & Library',
                      isActive: activeTabIndex == 0,
                      onTap: () {
                        Navigator.pop(context);
                        onSelectTab!(0);
                      },
                    ),
                    _drawerItem(
                      context,
                      icon: Icons.description_outlined,
                      label: 'Manage Disputes',
                      isActive: activeTabIndex == 1,
                      onTap: () {
                        Navigator.pop(context);
                        onSelectTab!(1);
                      },
                    ),
                    _drawerItem(
                      context,
                      icon: Icons.article_outlined,
                      label: 'Posts Moderation',
                      isActive: activeTabIndex == 2,
                      onTap: () {
                        Navigator.pop(context);
                        onSelectTab!(2);
                      },
                    ),
                    _drawerItem(
                      context,
                      icon: Icons.bar_chart_rounded,
                      label: 'User Statistics',
                      isActive: activeTabIndex == 3,
                      onTap: () {
                        Navigator.pop(context);
                        onSelectTab!(3);
                      },
                    ),
                    _drawerItem(
                      context,
                      icon: Icons.settings_outlined,
                      label: 'Website Settings',
                      isActive: activeTabIndex == 4,
                      onTap: () {
                        Navigator.pop(context);
                        onSelectTab!(4);
                      },
                    ),
                    SizedBox(height: 10.h),
                  ],
                  _sectionHeader('Management'),
                  _drawerItem(
                    context,
                    icon: Icons.workspace_premium_outlined,
                    label: 'Referral & Payouts',
                    isActive: false,
                    isGoldAccent: true,
                    showChevron: true,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AdminReferralScreen(),
                        ),
                      );
                    },
                  ),
                  if (onManageContent != null)
                    _drawerItem(
                      context,
                      icon: Icons.folder_copy_outlined,
                      label: 'Content Library',
                      isActive: false,
                      showChevron: true,
                      onTap: () {
                        Navigator.pop(context);
                        onManageContent!();
                      },
                    ),
                  if (onViewAllUsers != null)
                    _drawerItem(
                      context,
                      icon: Icons.people_outline_rounded,
                      label: 'All Users Directory',
                      isActive: false,
                      showChevron: true,
                      onTap: () {
                        Navigator.pop(context);
                        onViewAllUsers!();
                      },
                    ),
                ],
              ),
            ),

            // Pinned compact sign-out footer
            const Divider(height: 1, color: AdminDesign.cardBorder),
            Padding(
              padding: EdgeInsets.fromLTRB(14.w, 10.h, 14.w, 12.h),
              child: InkWell(
                onTap: () => _handleLogout(context),
                borderRadius: BorderRadius.circular(11.r),
                child: Container(
                  height: 42.h,
                  padding: EdgeInsets.symmetric(horizontal: 14.w),
                  decoration: BoxDecoration(
                    color: TruAgainUI.dangerBg,
                    borderRadius: BorderRadius.circular(11.r),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.logout_rounded,
                        size: 18.sp,
                        color: TruAgainUI.danger,
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        'Sign Out',
                        style: TextStyle(
                          fontSize: 13.5.sp,
                          fontWeight: FontWeight.w700,
                          color: TruAgainUI.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: EdgeInsets.fromLTRB(8.w, 4.h, 8.w, 6.h),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 10.sp,
          fontWeight: FontWeight.w700,
          color: AdminDesign.mutedText,
          letterSpacing: 0.9,
        ),
      ),
    );
  }

  Widget _drawerItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
    bool showChevron = false,
    bool isGoldAccent = false,
  }) {
    final Color iconBg = isActive
        ? AdminDesign.blue
        : isGoldAccent
            ? AdminDesign.goldBg
            : AdminDesign.mutedSurface;
    final Color iconColor = isActive
        ? Colors.white
        : isGoldAccent
            ? AdminDesign.goldText
            : AdminDesign.navy;

    return Padding(
      padding: EdgeInsets.only(bottom: 4.h),
      child: Material(
        color: isActive ? AdminDesign.blueBg : Colors.transparent,
        borderRadius: BorderRadius.circular(11.r),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11.r),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11.r),
              border: Border.all(
                color: isActive
                    ? const Color(0x330754C7)
                    : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 32.w,
                  height: 32.w,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(9.r),
                  ),
                  child: Icon(icon, size: 17.sp, color: iconColor),
                ),
                SizedBox(width: 11.w),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                      color: isActive ? AdminDesign.blue : AdminDesign.navy,
                    ),
                  ),
                ),
                if (isActive)
                  Container(
                    width: 6.w,
                    height: 6.w,
                    decoration: const BoxDecoration(
                      color: AdminDesign.blue,
                      shape: BoxShape.circle,
                    ),
                  )
                else if (showChevron)
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18.sp,
                    color: AdminDesign.mutedText,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Safe snackbar helper using ScaffoldMessenger instead of Get.snackbar.
void showAdminSnack(
  BuildContext context,
  String message, {
  bool isError = false,
  bool isSuccess = false,
}) {
  if (!context.mounted) return;
  final Color bgColor = isError
      ? TruAgainUI.danger
      : isSuccess
          ? const Color(0xFF059669)
          : AdminDesign.navy;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(
            color: Colors.white,
            fontSize: 13.5.sp,
            fontWeight: FontWeight.w500,
          ),
        ),
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10.r),
        ),
        margin: EdgeInsets.all(16.w),
      ),
    );
}
