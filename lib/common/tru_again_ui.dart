import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:truagain/constants/colors.dart';

/// Shared visual design tokens and reusable UI primitives for TruAgain.
class TruAgainUI {
  TruAgainUI._();

  static const Color pageBg = Color(0xFFF8FAFC);
  static const Color surfaceSoft = Color(0xFFF8F9FC);
  static const Color mutedSurface = Color(0xFFF1F5F9);
  static const Color backButtonFill = Color(0xFFF4F6FA);
  static const Color border = Color(0xFFE2E8F0);
  static const Color borderStrong = Color(0xFFCBD5E1);
  static const Color textPrimary = Color(0xFF09234B);
  static const Color textBody = Color(0xFF374151);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color hint = Color(0xFF94A3B8);

  static const Color gold = AppColors.achievementGold;
  static const Color goldBg = Color(0x26D9A21B);
  static const Color goldText = Color(0xFF9A710F);
  static const Color blueBg = Color(0x1A0754C7);

  static const Color successBg = Color(0xFFECFDF5);
  static const Color successBorder = Color(0xFFA7F3D0);
  static const Color successText = Color(0xFF065F46);
  static const Color successIcon = Color(0xFF059669);

  static const Color danger = Color(0xFFDC2626);
  static const Color dangerBorder = Color(0xFFFCA5A5);
  static const Color dangerBg = Color(0xFFFEF2F2);

  static BoxDecoration cardDecoration({
    Color color = Colors.white,
    Color borderColor = border,
    double radius = 16,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius.r),
      border: Border.all(color: borderColor, width: 1),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0A09234B),
          blurRadius: 10,
          offset: Offset(0, 3),
        ),
      ],
    );
  }

  static InputDecoration inputDecoration({
    String? hintText,
    String? labelText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    EdgeInsetsGeometry? contentPadding,
  }) {
    return InputDecoration(
      hintText: hintText,
      labelText: labelText,
      hintStyle: TextStyle(
        fontSize: 14.sp,
        color: hint,
        fontWeight: FontWeight.w400,
      ),
      filled: true,
      fillColor: surfaceSoft,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      contentPadding: contentPadding ??
          EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(color: border, width: 1.0),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(color: border, width: 1.0),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(
          color: AppColors.confidenceBlue,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(color: danger, width: 1.0),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(color: danger, width: 1.5),
      ),
    );
  }
}

/// Consistent rounded back/close button used across all TruAgain screens.
class TruAgainBackButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool isClose;

  const TruAgainBackButton({
    super.key,
    this.onPressed,
    this.isClose = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: TruAgainUI.backButtonFill,
      borderRadius: BorderRadius.circular(12.r),
      child: InkWell(
        onTap: onPressed ?? () => Navigator.of(context).maybePop(),
        borderRadius: BorderRadius.circular(12.r),
        child: Container(
          width: 44.w,
          height: 44.w,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: TruAgainUI.border, width: 1),
          ),
          child: Icon(
            isClose ? Icons.close_rounded : Icons.arrow_back_ios_new_rounded,
            size: isClose ? 20.sp : 18.sp,
            color: TruAgainUI.textPrimary,
          ),
        ),
      ),
    );
  }
}

/// Consistent flat white AppBar with the standard TruAgain logo & back button.
class TruAgainAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final Widget? titleWidget;
  final List<Widget>? actions;
  final bool showBackButton;
  final bool isCloseButton;
  final bool centerTitle;
  final VoidCallback? onBackPressed;
  final Color backgroundColor;
  final bool showBottomDivider;

  const TruAgainAppBar({
    super.key,
    this.title,
    this.titleWidget,
    this.actions,
    this.showBackButton = true,
    this.isCloseButton = false,
    this.centerTitle = true,
    this.onBackPressed,
    this.backgroundColor = Colors.white,
    this.showBottomDivider = true,
  });

  @override
  Size get preferredSize => Size.fromHeight(showBottomDivider ? 57.h : 56.h);

  @override
  Widget build(BuildContext context) {
    // Asks this screen's own route. Navigator.canPop also counts a screen that
    // is open on top, which left a back button on the main tabs.
    final bool shouldShowLeading = showBackButton &&
        (onBackPressed != null || (ModalRoute.of(context)?.canPop ?? false));

    return AppBar(
      backgroundColor: backgroundColor,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: shouldShowLeading ? centerTitle : false,
      titleSpacing: shouldShowLeading ? 8.w : 16.w,
      automaticallyImplyLeading: false,
      leadingWidth: shouldShowLeading ? 68.w : null,
      leading: shouldShowLeading
          ? Padding(
              padding: EdgeInsets.only(left: 16.w, top: 6.h, bottom: 6.h),
              child: TruAgainBackButton(
                isClose: isCloseButton,
                onPressed: onBackPressed,
              ),
            )
          : null,
      title: titleWidget ??
          Image.asset(
            'assets/images/brand/TruAgain_Primary_Color.png',
            height: 28.h,
            fit: BoxFit.contain,
          ),
      actions: actions,
      bottom: showBottomDivider
          ? const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(
                height: 1,
                thickness: 1,
                color: TruAgainUI.border,
              ),
            )
          : null,
    );
  }
}

/// Compact mobile-proportioned Trust Navy banner shared across member screens.
class TruAgainNavyBanner extends StatelessWidget {
  final IconData eyebrowIcon;
  final String eyebrowText;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? bottomContent;

  const TruAgainNavyBanner({
    super.key,
    required this.eyebrowIcon,
    required this.eyebrowText,
    required this.title,
    this.subtitle,
    this.trailing,
    this.bottomContent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.trustNavy,
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 16.h),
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
                        Icon(eyebrowIcon, size: 13.sp, color: TruAgainUI.gold),
                        SizedBox(width: 5.w),
                        Expanded(
                          child: Text(
                            eyebrowText.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5.sp,
                              fontWeight: FontWeight.w700,
                              color: TruAgainUI.gold,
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
          if (bottomContent != null) ...[
            SizedBox(height: 12.h),
            bottomContent!,
          ],
        ],
      ),
    );
  }
}

/// Trust Navy header strip used inside member dialogs and bottom sheets.
class TruAgainSheetHeader extends StatelessWidget {
  final IconData eyebrowIcon;
  final String eyebrowText;
  final String title;
  final String? subtitle;
  final VoidCallback? onClose;

  const TruAgainSheetHeader({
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
      color: AppColors.trustNavy,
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
                    Icon(eyebrowIcon, size: 13.5.sp, color: TruAgainUI.gold),
                    SizedBox(width: 6.w),
                    Flexible(
                      child: Text(
                        eyebrowText.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w700,
                          color: TruAgainUI.gold,
                          letterSpacing: 0.85,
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

/// Non-wrapping compact pill badge for statuses and counts.
class TruAgainBadgeChip extends StatelessWidget {
  final String label;
  final Color bgColor;
  final Color borderColor;
  final Color textColor;
  final IconData? icon;

  const TruAgainBadgeChip({
    super.key,
    required this.label,
    required this.bgColor,
    required this.borderColor,
    required this.textColor,
    this.icon,
  });

  factory TruAgainBadgeChip.blue(String label, {IconData? icon}) =>
      TruAgainBadgeChip(
        label: label,
        bgColor: TruAgainUI.blueBg,
        borderColor: const Color(0xFFBFDBFE),
        textColor: AppColors.confidenceBlue,
        icon: icon,
      );

  factory TruAgainBadgeChip.gold(String label, {IconData? icon}) =>
      TruAgainBadgeChip(
        label: label,
        bgColor: TruAgainUI.goldBg,
        borderColor: const Color(0x66D9A21B),
        textColor: TruAgainUI.goldText,
        icon: icon,
      );

  factory TruAgainBadgeChip.success(String label, {IconData? icon}) =>
      TruAgainBadgeChip(
        label: label,
        bgColor: TruAgainUI.successBg,
        borderColor: TruAgainUI.successBorder,
        textColor: TruAgainUI.successText,
        icon: icon,
      );

  factory TruAgainBadgeChip.danger(String label, {IconData? icon}) =>
      TruAgainBadgeChip(
        label: label,
        bgColor: TruAgainUI.dangerBg,
        borderColor: const Color(0xFFFECACA),
        textColor: TruAgainUI.danger,
        icon: icon,
      );

  factory TruAgainBadgeChip.neutral(String label, {IconData? icon}) =>
      TruAgainBadgeChip(
        label: label,
        bgColor: TruAgainUI.mutedSurface,
        borderColor: TruAgainUI.border,
        textColor: TruAgainUI.textSecondary,
        icon: icon,
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999.r),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12.sp, color: textColor),
            SizedBox(width: 4.w),
          ],
          Text(
            label,
            softWrap: false,
            overflow: TextOverflow.fade,
            style: TextStyle(
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w600,
              color: textColor,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Safe member snackbar helper using ScaffoldMessenger instead of Get.snackbar.
void showTruAgainSnack(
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
          : AppColors.trustNavy;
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

/// Consistent field label above inputs.
class TruAgainFieldLabel extends StatelessWidget {
  final String text;

  const TruAgainFieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 6.h),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13.sp,
          fontWeight: FontWeight.w600,
          color: TruAgainUI.textBody,
          letterSpacing: 0.1,
        ),
      ),
    );
  }
}

/// Consistent primary CTA button.
class TruAgainPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final double? height;
  final Color? backgroundColor;

  const TruAgainPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.height,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && !isLoading;
    return SizedBox(
      width: double.infinity,
      height: height ?? 52.h,
      child: ElevatedButton(
        onPressed: enabled ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor ?? AppColors.confidenceBlue,
          disabledBackgroundColor: const Color(0xFFE5E7EB),
          foregroundColor: Colors.white,
          disabledForegroundColor: const Color(0xFF9CA3AF),
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.r),
          ),
        ),
        child: isLoading
            ? SizedBox(
                width: 22.w,
                height: 22.w,
                child: const CircularProgressIndicator(
                  strokeWidth: 2.4,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 19.sp),
                    SizedBox(width: 8.w),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5.sp,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Consistent secondary outlined button (default or danger).
class TruAgainSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isDanger;
  final double? height;

  const TruAgainSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isDanger = false,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final Color fgColor =
        isDanger ? TruAgainUI.danger : AppColors.confidenceBlue;
    final Color bdColor =
        isDanger ? TruAgainUI.dangerBorder : TruAgainUI.border;
    final Color bgColor = isDanger ? TruAgainUI.dangerBg : Colors.white;

    return SizedBox(
      width: double.infinity,
      height: height ?? 52.h,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: fgColor,
          backgroundColor: bgColor,
          side: BorderSide(color: bdColor, width: 1.2),
          elevation: 0,
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.r),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 19.sp),
              SizedBox(width: 8.w),
            ],
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Properly styled checkbox that stays white when unchecked and brand blue when checked.
class TruAgainCheckbox extends StatelessWidget {
  final bool value;
  final ValueChanged<bool?>? onChanged;

  const TruAgainCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 22.w,
      height: 22.w,
      child: Checkbox(
        value: value,
        onChanged: onChanged,
        activeColor: AppColors.confidenceBlue,
        checkColor: Colors.white,
        fillColor: WidgetStateProperty.resolveWith<Color>((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.confidenceBlue;
          }
          return Colors.white;
        }),
        side: const BorderSide(
          color: TruAgainUI.borderStrong,
          width: 1.5,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5.r),
        ),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

/// Option item displayed inside [showTruAgainActionSheet].
class TruAgainSheetOption {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? iconColor;
  final Color? iconBg;

  const TruAgainSheetOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.iconColor,
    this.iconBg,
  });
}

/// Consistent TruAgain navy-headed bottom sheet for picking media or actions.
Future<void> showTruAgainActionSheet({
  required BuildContext context,
  required IconData eyebrowIcon,
  required String eyebrowText,
  required String title,
  String? subtitle,
  required List<TruAgainSheetOption> options,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    clipBehavior: Clip.antiAlias,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TruAgainSheetHeader(
              eyebrowIcon: eyebrowIcon,
              eyebrowText: eyebrowText,
              title: title,
              subtitle: subtitle,
              onClose: () => Navigator.of(sheetContext).pop(),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 18.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...options.map((option) {
                    final accent = option.iconColor ?? AppColors.confidenceBlue;
                    final bg = option.iconBg ?? TruAgainUI.blueBg;
                    return Padding(
                      padding: EdgeInsets.only(bottom: 10.h),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: option.onTap,
                          borderRadius: BorderRadius.circular(14.r),
                          child: Ink(
                            padding: EdgeInsets.symmetric(
                              horizontal: 14.w,
                              vertical: 13.h,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14.r),
                              border: Border.all(color: TruAgainUI.border),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42.w,
                                  height: 42.w,
                                  decoration: BoxDecoration(
                                    color: bg,
                                    borderRadius: BorderRadius.circular(11.r),
                                  ),
                                  child: Icon(
                                    option.icon,
                                    color: accent,
                                    size: 20.sp,
                                  ),
                                ),
                                SizedBox(width: 12.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        option.title,
                                        style: TextStyle(
                                          fontSize: 14.5.sp,
                                          fontWeight: FontWeight.w700,
                                          color: TruAgainUI.textPrimary,
                                        ),
                                      ),
                                      SizedBox(height: 2.h),
                                      Text(
                                        option.subtitle,
                                        style: TextStyle(
                                          fontSize: 12.sp,
                                          color: TruAgainUI.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: TruAgainUI.textSecondary,
                                  size: 20.sp,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  SizedBox(height: 4.h),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: TruAgainUI.textPrimary,
                        side: const BorderSide(color: TruAgainUI.border),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 13.5.sp,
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

/// Asks the member to confirm. Returns false when they cancel or tap outside.
Future<bool> showTruAgainConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(
            confirmLabel,
            style: const TextStyle(color: TruAgainUI.danger),
          ),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// The same question for members and admins before they are signed out.
Future<bool> confirmLogout(BuildContext context) => showTruAgainConfirm(
      context,
      title: 'Log out?',
      message: 'You will need to log in again to use TruAgain.',
      confirmLabel: 'Log out',
    );
