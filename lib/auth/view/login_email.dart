import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/auth/controller/auth_controller.dart';
import 'package:truagain/auth/view/combined_signup.dart';
import 'package:truagain/constants/colors.dart';

import '../../common/tru_again_ui.dart';

class LoginEmailScreen extends StatefulWidget {
  const LoginEmailScreen({super.key});

  @override
  State<LoginEmailScreen> createState() => _LoginEmailScreenState();
}

class _LoginEmailScreenState extends State<LoginEmailScreen> {
  final emailController = TextEditingController();
  final passController = TextEditingController();
  bool _passwordVisible = false;
  final TextEditingController _forgotPasswordEmailController = TextEditingController();

  final authController = Get.put(AuthController());
  var isLoading = false;
  String? _errorMessage;
  Timer? _errorTimer;

  bool get _canSubmit =>
      !isLoading &&
      emailController.text.trim().contains('@') &&
      passController.text.isNotEmpty;

  void _onFieldsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    emailController.addListener(_onFieldsChanged);
    passController.addListener(_onFieldsChanged);
  }

  void _setErrorMessage(String message) {
    _errorTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _errorMessage = message;
    });
    _errorTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) {
        setState(() {
          _errorMessage = null;
        });
      }
    });
  }

  void _clearErrorMessage() {
    if (_errorMessage != null) {
      _errorTimer?.cancel();
      setState(() {
        _errorMessage = null;
      });
    }
  }

  void _showSnack(String message, {bool isError = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
              isError ? TruAgainUI.danger : TruAgainUI.successIcon,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10.r),
          ),
        ),
      );
  }

  // Show forgot password dialog
  void _showForgotPasswordDialog() {
    _forgotPasswordEmailController.text = emailController.text;

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final bool canSendReset =
                _forgotPasswordEmailController.text.trim().contains('@');
            return Dialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              insetPadding: EdgeInsets.symmetric(horizontal: 20.w),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20.r),
              ),
              child: Padding(
                padding: EdgeInsets.all(22.w),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44.w,
                          height: 44.w,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F6FC),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Icon(
                            Icons.lock_reset_rounded,
                            color: AppColors.confidenceBlue,
                            size: 24.sp,
                          ),
                        ),
                        const Spacer(),
                        TruAgainBackButton(
                          isClose: true,
                          onPressed: () => Navigator.of(dialogContext).pop(),
                        ),
                      ],
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      "Reset Password",
                      style: TextStyle(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.w700,
                        color: TruAgainUI.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      "Enter your email address and we'll send you a link to reset your password.",
                      style: TextStyle(
                        fontSize: 13.5.sp,
                        color: TruAgainUI.textSecondary,
                        height: 1.45,
                      ),
                    ),
                    SizedBox(height: 18.h),
                    const TruAgainFieldLabel("Email Address"),
                    TextField(
                      controller: _forgotPasswordEmailController,
                      onChanged: (_) => setDialogState(() {}),
                      keyboardType: TextInputType.emailAddress,
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w500,
                        color: TruAgainUI.textPrimary,
                      ),
                      decoration: TruAgainUI.inputDecoration(
                        hintText: "you@example.com",
                        prefixIcon: Icon(
                          Icons.mail_outline_rounded,
                          color: TruAgainUI.textSecondary,
                          size: 20.sp,
                        ),
                      ),
                    ),
                    SizedBox(height: 20.h),
                    Row(
                      children: [
                        Expanded(
                          child: TruAgainSecondaryButton(
                            label: "Cancel",
                            height: 48.h,
                            onPressed: () => Navigator.of(dialogContext).pop(),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: TruAgainPrimaryButton(
                            label: "Send Link",
                            height: 48.h,
                            onPressed: canSendReset
                                ? () {
                                    Navigator.of(dialogContext).pop();
                                    authController.forgotPassword(
                                      _forgotPasswordEmailController.text,
                                      onSuccess: (msg) =>
                                          _showSnack(msg, isError: false),
                                      onError: (err) => _showSnack(err),
                                    );
                                  }
                                : null,
                          ),
                        ),
                      ],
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
  void dispose() {
    _errorTimer?.cancel();
    emailController.removeListener(_onFieldsChanged);
    passController.removeListener(_onFieldsChanged);
    emailController.dispose();
    passController.dispose();
    _forgotPasswordEmailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: TruAgainAppBar(
          showBottomDivider: true,
          titleWidget: Image.asset(
            'assets/images/brand/TruAgain_Primary_Color.png',
            height: 36.h,
            fit: BoxFit.contain,
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 24.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Welcome Back",
                  style: TextStyle(
                    fontSize: 28.sp,
                    fontWeight: FontWeight.w700,
                    color: TruAgainUI.textPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  "Enter the email associated with your TruAgain account",
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: TruAgainUI.textSecondary,
                    height: 1.4,
                  ),
                ),
                SizedBox(height: 24.h),
                const TruAgainFieldLabel("Email Address"),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _clearErrorMessage(),
                  style: TextStyle(
                    fontSize: 15.sp,
                    color: TruAgainUI.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: TruAgainUI.inputDecoration(
                    hintText: 'you@example.com',
                    prefixIcon: Icon(
                      Icons.mail_outline_rounded,
                      color: TruAgainUI.textSecondary,
                      size: 20.sp,
                    ),
                  ),
                ),
                SizedBox(height: 16.h),
                const TruAgainFieldLabel("Password"),
                TextField(
                  obscureText: !_passwordVisible,
                  controller: passController,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => _clearErrorMessage(),
                  style: TextStyle(
                    fontSize: 15.sp,
                    color: TruAgainUI.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: TruAgainUI.inputDecoration(
                    hintText: 'Enter your password',
                    prefixIcon: Icon(
                      Icons.lock_outline_rounded,
                      color: TruAgainUI.textSecondary,
                      size: 20.sp,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _passwordVisible
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: TruAgainUI.textSecondary,
                        size: 20.sp,
                      ),
                      onPressed: () {
                        setState(() {
                          _passwordVisible = !_passwordVisible;
                        });
                      },
                    ),
                  ),
                ),
                SizedBox(height: 8.h),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _showForgotPasswordDialog,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(50, 30),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      alignment: Alignment.centerRight,
                    ),
                    child: Text(
                      "Forgot Password?",
                      style: TextStyle(
                        fontSize: 13.5.sp,
                        color: AppColors.confidenceBlue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                if (_errorMessage != null) ...[
                  SizedBox(height: 14.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: 14.w,
                      vertical: 12.h,
                    ),
                    decoration: BoxDecoration(
                      color: TruAgainUI.dangerBg,
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(color: TruAgainUI.dangerBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          color: TruAgainUI.danger,
                          size: 20.sp,
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _errorMessage!,
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w500,
                                  color: TruAgainUI.danger,
                                  height: 1.35,
                                ),
                              ),
                              if (_errorMessage!
                                  .toLowerCase()
                                  .contains('create an account')) ...[
                                SizedBox(height: 6.h),
                                GestureDetector(
                                  onTap: () => Get.to(
                                      () => const CombinedSignUpScreen()),
                                  child: Text(
                                    'Create Account →',
                                    style: TextStyle(
                                      fontSize: 12.5.sp,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.confidenceBlue,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                SizedBox(height: 20.h),
                TruAgainPrimaryButton(
                  label: "Continue",
                  isLoading: isLoading,
                  onPressed: _canSubmit
                      ? () async {
                          FocusScope.of(context).unfocus();
                          _clearErrorMessage();
                          setState(() {
                            isLoading = true;
                          });
                          await authController.loginWithEmailAndPassword(
                            emailController.text,
                            passController.text,
                            onError: _setErrorMessage,
                          );
                          if (mounted) {
                            setState(() {
                              isLoading = false;
                            });
                          }
                        }
                      : null,
                ),
                SizedBox(height: 20.h),
                Center(
                  child: GestureDetector(
                    onTap: () {
                      Get.to(() => const CombinedSignUpScreen());
                    },
                    child: RichText(
                      text: TextSpan(
                        text: "Don't have an account? ",
                        style: TextStyle(
                          color: TruAgainUI.textSecondary,
                          fontSize: 14.sp,
                        ),
                        children: const [
                          TextSpan(
                            text: "Sign Up",
                            style: TextStyle(
                              color: AppColors.pieChartOrange,
                              fontWeight: FontWeight.w700,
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
        ),
      ),
    );
  }
}
