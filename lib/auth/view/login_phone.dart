import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl_phone_number_input/intl_phone_number_input.dart';
import 'package:truagain/auth/view/auth_page.dart';
import 'package:truagain/auth/view/login_email.dart';
import 'package:truagain/auth/view/combined_signup.dart';
import 'package:truagain/auth/view/otp_screen.dart';
import 'package:truagain/constants/colors.dart';

import '../../common/custom_loading_indicator.dart';
import '../../common/tru_again_ui.dart';
import '../controller/auth_controller.dart';

class LoginPhoneScreen extends StatefulWidget {
  const LoginPhoneScreen({super.key});

  @override
  _LoginPhoneScreenState createState() => _LoginPhoneScreenState();
}

class _LoginPhoneScreenState extends State<LoginPhoneScreen> {
  final TextEditingController _controller = TextEditingController();
  final PhoneNumber _initialNumber = PhoneNumber(isoCode: 'US');
  String _phoneNumber = '+1';
  final authController = Get.put(AuthController());
  bool isLoading = false;

  bool get _canSubmit =>
      !isLoading &&
      _controller.text.replaceAll(RegExp(r'\D'), '').length >= 7;

  void _onPhoneChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onPhoneChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onPhoneChanged);
    _controller.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: TruAgainUI.danger,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10.r),
          ),
        ),
      );
  }

  void signUp(String phoneNumber) {
    if (_controller.text.contains(' ')) {
      _showSnack('Number cannot have white spaces in between');
    } else if (_controller.text.isEmpty) {
      _showSnack('Number cannot be empty');
    } else {
      if (!isLoading) {
        _handleLogin();
      }
    }
  }

  Future<void> _handleLogin() async {
    setState(() {
      isLoading = true;
    });

    // Initiate phone verification
    try {
      await authController.loginWithPhoneCombined(
        _controller.text,
        _phoneNumber,
        onCodeSent: () {
          setState(() {
            isLoading = false;
          });
          // Navigate to old OTP screen
          Get.to(() => const OtpScreen(login: true));
        },
        onError: (String error) {
          setState(() {
            isLoading = false;
          });
          _showSnack(error);
        },
        onAutoVerified: () {
          setState(() {
            isLoading = false;
          });
          // Auto-verified, user will be logged in automatically
          // Navigate to CustomNavBar after successful auto-verification
          Get.offAll(() => const AuthPage(), predicate: (_) => false);
        },
      );
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      debugPrint('Failed to send OTP: $e');
      _showSnack('Failed to send the code. Please try again.');
    }
  }


  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: TruAgainAppBar(
          showBackButton: false,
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
                  "Enter the phone number associated with your TruAgain account",
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: TruAgainUI.textSecondary,
                    height: 1.4,
                  ),
                ),
                SizedBox(height: 24.h),
                const TruAgainFieldLabel('Phone Number'),
                InternationalPhoneNumberInput(
                  onInputChanged: (PhoneNumber number) {
                    log(number.phoneNumber.toString());
                    setState(() {
                      _phoneNumber = number.phoneNumber ?? '';
                    });
                  },
                  selectorConfig: SelectorConfig(
                    selectorType: PhoneInputSelectorType.BOTTOM_SHEET,
                    showFlags: true,
                    leadingPadding: 12.w,
                    trailingSpace: false,
                    setSelectorButtonAsPrefixIcon: true,
                  ),
                  ignoreBlank: false,
                  autoValidateMode: AutovalidateMode.disabled,
                  selectorTextStyle: TextStyle(
                    fontSize: 15.sp,
                    color: TruAgainUI.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                  textStyle: TextStyle(
                    fontSize: 15.sp,
                    color: TruAgainUI.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                  initialValue: _initialNumber,
                  textFieldController: _controller,
                  formatInput: false,
                  inputDecoration: TruAgainUI.inputDecoration(
                    hintText: '4151234567',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                    decimal: true,
                  ),
                ),
                SizedBox(height: 28.h),
                isLoading
                    ? const Center(child: CustomLoadingIndicator(size: 30))
                    : TruAgainPrimaryButton(
                        label: 'Continue',
                        onPressed:
                            _canSubmit ? () => signUp(_controller.text) : null,
                      ),
                SizedBox(height: 20.h),
                Row(
                  children: [
                    const Expanded(child: Divider(color: TruAgainUI.border)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12.w),
                      child: Text(
                        'or',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: TruAgainUI.textSecondary,
                        ),
                      ),
                    ),
                    const Expanded(child: Divider(color: TruAgainUI.border)),
                  ],
                ),
                SizedBox(height: 20.h),
                TruAgainSecondaryButton(
                  label: 'Continue With Email',
                  icon: Icons.email_outlined,
                  onPressed: () {
                    Get.to(() => const LoginEmailScreen());
                  },
                ),
                SizedBox(height: 20.h),
                Center(
                  child: RichText(
                    text: TextSpan(
                      text: "Don't have an account? ",
                      style: TextStyle(
                        color: TruAgainUI.textSecondary,
                        fontSize: 14.sp,
                      ),
                      children: [
                        TextSpan(
                          text: 'Sign Up',
                          style: TextStyle(
                            color: AppColors.pieChartOrange,
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w700,
                          ),
                          recognizer: TapGestureRecognizer()
                            ..onTap = () {
                              Get.to(() => const CombinedSignUpScreen());
                            },
                        ),
                      ],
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
