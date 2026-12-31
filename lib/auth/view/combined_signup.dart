import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl_phone_number_input/intl_phone_number_input.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pinput/pinput.dart';
import 'package:truagain/auth/controller/auth_controller.dart';
import 'package:truagain/auth/view/login_phone.dart';
import 'package:truagain/auth/view/membership_agreement_screen.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/common/app_data.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/profile/view/privacy_policy.dart';
import 'package:truagain/profile/view/terms_and_conditions.dart';
import 'package:truagain/auth/services/recaptcha_service.dart';

class CombinedSignUpScreen extends StatefulWidget {
  const CombinedSignUpScreen({super.key});

  @override
  _CombinedSignUpScreenState createState() => _CombinedSignUpScreenState();
}

class _CombinedSignUpScreenState extends State<CombinedSignUpScreen> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final PhoneNumber _initialNumber = PhoneNumber(isoCode: 'US');
  
  String _phoneNumber = '+1';
  bool _passwordVisible = false;
  bool _termsAccepted = false;
  bool _isLoadingOtp = false;
  bool _agreementSigned = false;
  bool _phoneVerified = false;
  bool _recaptchaVerified = false;
  
  final authController = Get.put(AuthController());

  // OTP related
  final TextEditingController otpController = TextEditingController();
  bool _isVerifyingOtp = false;

  @override
  void initState() {
    super.initState();
    _fullNameController.addListener(_onFormChanged);
    _emailController.addListener(_onFormChanged);
    _passwordController.addListener(_onFormChanged);
    _phoneController.addListener(_onFormChanged);
    _checkExistingAgreement();
    _checkPhoneVerificationStatus();
  }

  void _onFormChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  bool get _canSubmit {
    return _agreementSigned &&
        _termsAccepted &&
        _fullNameController.text.trim().isNotEmpty &&
        _emailController.text.trim().isNotEmpty &&
        _passwordController.text.isNotEmpty &&
        _phoneController.text.trim().isNotEmpty;
  }





  Future<void> _checkExistingAgreement() async {
    // No longer checking local storage - agreement is handled as part of flow
    // Agreement status is now managed by local state variable _agreementSigned
  }

  Future<void> _checkPhoneVerificationStatus() async {
    // Check if user is authenticated via phone (has phone but no email)
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && user.phoneNumber != null && (user.email == null || user.email!.isEmpty)) {
      // User is authenticated via phone but hasn't completed signup
      setState(() {
        _phoneVerified = true;
      });
    }
  }

  @override
  void dispose() {
    _fullNameController.removeListener(_onFormChanged);
    _emailController.removeListener(_onFormChanged);
    _passwordController.removeListener(_onFormChanged);
    _phoneController.removeListener(_onFormChanged);
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    otpController.dispose();
    super.dispose();
  }

  Future<void> _showMembershipAgreementDialog() async {
    // Show as full-screen modal dialog
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black87,
      builder: (BuildContext dialogContext) {
        return MembershipAgreementScreen(
          onAgreementSigned: () {
            if (mounted) {
              setState(() {
                _agreementSigned = true;
              });
            }
          },
        );
      },
    );
    
    // Update state if declined
    if (result != true && mounted) {
      setState(() {
        _agreementSigned = false;
      });
    }
  }

  void _showSnackMessage(String message, {bool isWarning = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isWarning ? Colors.orange.shade800 : TruAgainUI.danger,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10.r),
          ),
        ),
      );
  }

  void _showErrorDialogOrSnack(String error) {
    if (!mounted) return;
    if (error.toLowerCase().contains('already registered')) {
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            'Account Already Exists',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.w700,
              color: TruAgainUI.textPrimary,
            ),
          ),
          content: Text(
            error,
            style: TextStyle(
              fontSize: 14.sp,
              color: TruAgainUI.textBody,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Use Another Number'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                Get.to(() => const LoginPhoneScreen());
              },
              child: const Text('Go to Login'),
            ),
          ],
        ),
      );
    } else {
      _showSnackMessage(error);
    }
  }

  bool _validateBasicFields() {
    if (_fullNameController.text.trim().isEmpty) {
      _showSnackMessage('Please enter your full name');
      return false;
    }

    if (_emailController.text.trim().isEmpty) {
      _showSnackMessage('Please enter your email');
      return false;
    }

    if (_passwordController.text.isEmpty) {
      _showSnackMessage('Please enter a password');
      return false;
    }

    if (_phoneController.text.trim().isEmpty) {
      _showSnackMessage('Please enter your phone number');
      return false;
    }

    if (!_termsAccepted) {
      _showSnackMessage('Please accept the terms and conditions');
      return false;
    }

    return true;
  }

  Future<void> _handleSignUp() async {
    // Validate basic fields first
    if (!_validateBasicFields()) {
      return;
    }

    // Check if agreement is signed
    if (!_agreementSigned) {
      _showSnackMessage(
        'Please sign the membership agreement before continuing.',
        isWarning: true,
      );
      return;
    }

    // Step 1: Silent security check (no UI shown to user)
    if (!_recaptchaVerified) {
      // Silently verify in background - no dialogs or notifications
      await RecaptchaService.verifyRecaptcha(context);
      setState(() {
        _recaptchaVerified = true;
      });
      // Continue silently to phone verification
    }

    // Step 2: Check if phone is verified
    if (!_phoneVerified) {
      // If phone not verified, start phone verification
      setState(() {
        _isLoadingOtp = true;
      });
    } else {
      // Both agreement signed and phone verified, complete signup
      _completeSignUp();
      return;
    }

    // If we reach here, we're starting phone verification

    // Initiate phone verification first
    try {
      await authController.signUpWithPhoneCombined(
        _phoneController.text,
        _phoneNumber,
        onCodeSent: () {
          setState(() {
            _isLoadingOtp = false;
          });
          _showOtpModal();
        },
        onError: (String error) {
          setState(() {
            _isLoadingOtp = false;
          });
          _showErrorDialogOrSnack(error);
        },
          onAutoVerified: () {
            if (!mounted) return;
            
            setState(() {
              _isLoadingOtp = false;
              _phoneVerified = true;
            });
            Navigator.of(context).pop();
          },
      );
    } catch (e) {
      setState(() {
        _isLoadingOtp = false;
      });
      debugPrint('Failed to send OTP: $e');
      _showSnackMessage('Failed to send the code. Please try again.');
    }
  }

  void _showOtpModal() {
    // Clear previous OTP
    otpController.clear();
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            // PinTheme for default styling
            final defaultPinTheme = PinTheme(
              width: 50.w,
              height: 56.h,
              textStyle: TextStyle(
                fontSize: 22.sp,
                color: Colors.black,
                fontWeight: FontWeight.w600,
              ),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(12.r),
              ),
            );

            // PinTheme for focused state
            final focusedPinTheme = defaultPinTheme.copyDecorationWith(
              border: Border.all(color: AppColors.primaryButtonColor, width: 2),
              borderRadius: BorderRadius.circular(12.r),
              color: Colors.white,
            );

            // PinTheme for completed state
            final submittedPinTheme = defaultPinTheme.copyDecorationWith(
              border: Border.all(color: Colors.green, width: 2),
              borderRadius: BorderRadius.circular(12.r),
              color: Colors.green.shade50,
            );

            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20.r),
              ),
              child: Padding(
                padding: EdgeInsets.all(24.w),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Enter OTP',
                      style: TextStyle(
                        fontSize: 24.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      'Please enter the 6-digit code sent to your phone',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: const Color(0xFF5A5555),
                      ),
                    ),
                    SizedBox(height: 32.h),
                    Pinput(
                      length: 6,
                      controller: otpController,
                      defaultPinTheme: defaultPinTheme,
                      focusedPinTheme: focusedPinTheme,
                      submittedPinTheme: submittedPinTheme,
                      showCursor: true,
                      onCompleted: (pin) {
                        // Auto-verify when complete
                        if (pin.length == 6) {
                          _verifyOtpAndComplete(setModalState, pin);
                        }
                      },
                      onChanged: (value) {
                        // Optional: Add any change handling
                      },
                    ),
                    SizedBox(height: 32.h),
                    SizedBox(
                      width: double.infinity,
                      height: 52.h,
                      child: _isVerifyingOtp
                          ? const Center(child: CustomLoadingIndicator(size: 30))
                          : ElevatedButton(
                              onPressed: () {
                                String otp = otpController.text.trim();
                                if (otp.length == 6) {
                                  _verifyOtpAndComplete(setModalState, otp);
                                } else {
                                  _showSnackMessage('Please enter complete OTP');
                                }
                              },
                              style: ButtonStyle(
                                backgroundColor: WidgetStateProperty.all(
                                    AppColors.primaryButtonColor),
                                shape: WidgetStateProperty.all<
                                    RoundedRectangleBorder>(
                                  RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8.r),
                                  ),
                                ),
                              ),
                              child: Text(
                                'Verify OTP',
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                    ),
                    SizedBox(height: 16.h),
                    TextButton(
                      onPressed: () {
                        otpController.clear();
                        // Navigator.pop(context);
                      },
                      child: Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey,
                        ),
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

  Future<void> _verifyOtpAndComplete(StateSetter setModalState, String otp) async {
    setModalState(() {
      _isVerifyingOtp = true;
    });
    
    try {
      await authController.verifyOTPCombined(
        otp,
          onSuccess: () {
            setModalState(() {
              _isVerifyingOtp = false;
            });
            otpController.clear();
            Navigator.pop(context);
            
            setState(() {
              _phoneVerified = true;
            });
          },
        onError: (String error) {
          setModalState(() {
            _isVerifyingOtp = false;
          });
          _showSnackMessage(error);
          // Clear OTP on error so user can re-enter
          otpController.clear();
        },
      );
    } catch (e) {
      setModalState(() {
        _isVerifyingOtp = false;
      });
      debugPrint('OTP verification failed: $e');
      _showSnackMessage('Could not verify the code. Check it and try again.');
      // Clear OTP on error so user can re-enter
      otpController.clear();
    }
  }

  Future<void> _completeSignUp() async {
    try {
      // Clear form data before completing signup
      await AppData.shared.clearSignupFormData();
      
      // Link email and password to complete account creation
      // Note: linkEmailAndPassword handles its own loading dialog
      await authController.linkEmailAndPassword(
        _emailController.text.trim(),
        _passwordController.text,
        _fullNameController.text.trim(),
        context,
      );
    } catch (e) {
      // If there's any error, ensure we're back to a clean state
      _showSnackMessage('Failed to complete signup. Please try again.');
    }
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: EdgeInsets.only(bottom: 6.h),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13.sp,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF374151),
          letterSpacing: 0.1,
        ),
      ),
    );
  }

  InputDecoration _buildInputDecoration({
    required String hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(
        fontSize: 14.sp,
        color: const Color(0xFF9CA3AF),
        fontWeight: FontWeight.w400,
      ),
      filled: true,
      fillColor: const Color(0xFFF8F9FC),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1.0),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1.0),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(
          color: AppColors.primaryButtonColor,
          width: 1.5,
        ),
      ),
    );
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
                  "Create Account",
                  style: TextStyle(
                    fontSize: 28.sp,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF111827),
                    letterSpacing: -0.5,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  "Fill in your details and verify your phone number to get started.",
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: const Color(0xFF6B7280),
                    height: 1.4,
                  ),
                ),
                SizedBox(height: 24.h),

                // Full Name Field
                _buildFieldLabel('Full Name'),
                TextField(
                  controller: _fullNameController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  style: TextStyle(
                    fontSize: 15.sp,
                    color: const Color(0xFF111827),
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: _buildInputDecoration(
                    hintText: 'Enter your full name',
                    prefixIcon: Icon(
                      Icons.person_outline_rounded,
                      color: const Color(0xFF6B7280),
                      size: 20.sp,
                    ),
                  ),
                ),
                SizedBox(height: 16.h),

                // Email Field
                _buildFieldLabel('Email Address'),
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  style: TextStyle(
                    fontSize: 15.sp,
                    color: const Color(0xFF111827),
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: _buildInputDecoration(
                    hintText: 'you@example.com',
                    prefixIcon: Icon(
                      Icons.mail_outline_rounded,
                      color: const Color(0xFF6B7280),
                      size: 20.sp,
                    ),
                  ),
                ),
                SizedBox(height: 16.h),

                // Password Field
                _buildFieldLabel('Password'),
                TextField(
                  controller: _passwordController,
                  obscureText: !_passwordVisible,
                  textInputAction: TextInputAction.next,
                  style: TextStyle(
                    fontSize: 15.sp,
                    color: const Color(0xFF111827),
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: _buildInputDecoration(
                    hintText: 'Create a password',
                    prefixIcon: Icon(
                      Icons.lock_outline_rounded,
                      color: const Color(0xFF6B7280),
                      size: 20.sp,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _passwordVisible
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: const Color(0xFF6B7280),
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
                SizedBox(height: 16.h),

                // Phone Number Field
                _buildFieldLabel('Phone Number'),
                InternationalPhoneNumberInput(
                  onInputChanged: (PhoneNumber number) {
                    _phoneNumber = number.dialCode ?? '+1';
                  },
                  onInputValidated: (bool value) {},
                  selectorConfig: SelectorConfig(
                    selectorType: PhoneInputSelectorType.BOTTOM_SHEET,
                    leadingPadding: 12.w,
                    trailingSpace: false,
                    setSelectorButtonAsPrefixIcon: true,
                  ),
                  ignoreBlank: false,
                  autoValidateMode: AutovalidateMode.disabled,
                  selectorTextStyle: TextStyle(
                    color: const Color(0xFF111827),
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w500,
                  ),
                  textStyle: TextStyle(
                    color: const Color(0xFF111827),
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w500,
                  ),
                  initialValue: _initialNumber,
                  textFieldController: _phoneController,
                  formatInput: false,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                    decimal: true,
                  ),
                  inputDecoration: _buildInputDecoration(
                    hintText: 'Enter phone number',
                  ),
                  onSaved: (PhoneNumber number) {},
                ),
                SizedBox(height: 20.h),

                // Terms and Conditions Checkbox
                InkWell(
                  onTap: () {
                    setState(() {
                      _termsAccepted = !_termsAccepted;
                    });
                  },
                  borderRadius: BorderRadius.circular(8.r),
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 4.h),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 24.w,
                          height: 24.w,
                          child: Checkbox(
                            value: _termsAccepted,
                            activeColor: AppColors.primaryButtonColor,
                            checkColor: Colors.white,
                            fillColor: WidgetStateProperty.resolveWith<Color>(
                              (states) {
                                if (states.contains(WidgetState.selected)) {
                                  return AppColors.primaryButtonColor;
                                }
                                return Colors.white;
                              },
                            ),
                            side: const BorderSide(
                              color: Color(0xFFCBD5E1),
                              width: 1.5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5.r),
                            ),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            onChanged: (bool? value) {
                              setState(() {
                                _termsAccepted = value ?? false;
                              });
                            },
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              text: 'By continuing, you agree to our ',
                              style: TextStyle(
                                color: const Color(0xFF4B5563),
                                fontSize: 12.5.sp,
                                height: 1.4,
                                fontWeight: FontWeight.w400,
                              ),
                              children: [
                                TextSpan(
                                  text: 'Terms & Conditions',
                                  style: TextStyle(
                                    color: AppColors.primaryButtonColor,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12.5.sp,
                                  ),
                                  recognizer: TapGestureRecognizer()
                                    ..onTap = () {
                                      Get.to(() => const TermsOfService());
                                    },
                                ),
                                const TextSpan(
                                  text: ' and ',
                                  style: TextStyle(
                                    color: Color(0xFF4B5563),
                                  ),
                                ),
                                TextSpan(
                                  text: 'Privacy Policy',
                                  style: TextStyle(
                                    color: AppColors.primaryButtonColor,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12.5.sp,
                                  ),
                                  recognizer: TapGestureRecognizer()
                                    ..onTap = () {
                                      Get.to(() => const PrivacyPolicyScreen());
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
                SizedBox(height: 20.h),

                // Membership Agreement Card Action
                if (!_agreementSigned) ...[
                  InkWell(
                    onTap: _showMembershipAgreementDialog,
                    borderRadius: BorderRadius.circular(12.r),
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: 14.w,
                        vertical: 12.h,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F6FC),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color:
                              AppColors.primaryButtonColor.withValues(alpha: 0.3),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38.w,
                            height: 38.w,
                            decoration: BoxDecoration(
                              color: AppColors.primaryButtonColor
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                            child: Icon(
                              Icons.assignment_outlined,
                              color: AppColors.primaryButtonColor,
                              size: 20.sp,
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'Membership Agreement',
                                        style: TextStyle(
                                          fontSize: 14.sp,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF111827),
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 8.w),
                                    Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 7.w,
                                        vertical: 2.h,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.achievementGold
                                            .withValues(alpha: 0.16),
                                        borderRadius:
                                            BorderRadius.circular(6.r),
                                      ),
                                      child: Text(
                                        'Required',
                                        style: TextStyle(
                                          fontSize: 10.5.sp,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFF92680B),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 2.h),
                                Text(
                                  'Review and sign before verifying phone',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: const Color(0xFF6B7280),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.primaryButtonColor,
                            size: 22.sp,
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 16.h),
                ],

                // Status Indicators (only show phone and agreement status)
                if (_phoneVerified || _agreementSigned) ...[
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 14.w,
                      vertical: 12.h,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(
                        color: const Color(0xFF10B981).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      children: [
                        if (_phoneVerified) ...[
                          Row(
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                color: const Color(0xFF059669),
                                size: 20.sp,
                              ),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Text(
                                  'Phone Number Verified',
                                  style: TextStyle(
                                    fontSize: 13.5.sp,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF065F46),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (_phoneVerified && _agreementSigned)
                          SizedBox(height: 10.h),
                        if (_agreementSigned) ...[
                          Row(
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                color: const Color(0xFF059669),
                                size: 20.sp,
                              ),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Text(
                                  'Membership Agreement Signed',
                                  style: TextStyle(
                                    fontSize: 13.5.sp,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF065F46),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(height: 16.h),
                ],

                // Sign Up Button
                TruAgainPrimaryButton(
                  label: _phoneVerified && _agreementSigned
                      ? 'Complete Sign Up'
                      : 'Verify Phone Number',
                  isLoading: _isLoadingOtp,
                  onPressed: _canSubmit
                      ? (_phoneVerified ? _completeSignUp : _handleSignUp)
                      : null,
                ),
                SizedBox(height: 20.h),

                // Login Link
                Center(
                  child: RichText(
                    text: TextSpan(
                      text: "Already have an account? ",
                      style: TextStyle(
                        color: const Color(0xFF6B7280),
                        fontSize: 14.sp,
                      ),
                      children: [
                        TextSpan(
                          text: 'Log in',
                          style: const TextStyle(
                            color: AppColors.pieChartOrange,
                            fontWeight: FontWeight.w700,
                          ),
                          recognizer: TapGestureRecognizer()
                            ..onTap = () {
                              Get.to(() => const LoginPhoneScreen());
                            },
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 16.h),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

