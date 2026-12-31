import 'package:truagain/common/app_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/auth/view/login_phone.dart';
import 'package:truagain/auth/view/combined_signup.dart';

import '../../common/custom_loading_indicator.dart';
import '../../common/tru_again_ui.dart';
import '../controller/auth_controller.dart';

class OtpScreen extends StatefulWidget {
  final bool login;
  const OtpScreen({super.key, required this.login});

  @override
  _OtpScreenState createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  // List to hold OTP values
  List<String> otpValues = List.filled(6, '');
  final authController = Get.put(AuthController());
  // OTP Text Controllers
  List<TextEditingController> otpControllers =
      List.generate(6, (index) => TextEditingController());
  bool isLoading = false;
  @override
  void dispose() {
    // Dispose controllers
    for (var controller in otpControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ScreenUtil.init(context,
        designSize: const Size(375, 812)); // Adjust for screen responsiveness

    return WillPopScope(
      // Prevent back navigation that might allow bypassing OTP verification
      onWillPop: () async {
        // Show dialog asking if user wants to cancel authentication
        bool shouldPop = await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Cancel Authentication?'),
            content: const Text('Are you sure you want to cancel the OTP verification?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('No'),
              ),
              TextButton(
                onPressed: () {
                  // Navigate to appropriate screen based on login flag
                  if (widget.login) {
                    // Go back to phone login screen
                    Get.off(() => const LoginPhoneScreen());
                  } else {
                    // Go back to signup screen
                    Get.off(() => const CombinedSignUpScreen());
                  }
                },
                child: const Text('Yes'),
              ),
            ],
          ),
        ) ?? false;
        return shouldPop;
      },
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar: TruAgainAppBar(
            title: 'Verify Code',
            onBackPressed: () => Navigator.of(context).maybePop(),
          ),
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(20.w),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Enter OTP Code',
                    style: TextStyle(
                      fontSize: 24.sp,
                      fontWeight: FontWeight.w700,
                      color: TruAgainUI.textPrimary,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'Please enter the 6-digit OTP code sent to your phone',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: TruAgainUI.textSecondary,
                    ),
                  ),
                  SizedBox(height: 32.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(6, (index) => _buildOtpBox(index)),
                  ),
                  SizedBox(height: 32.h),
                  isLoading
                      ? const Center(child: CustomLoadingIndicator(size: 30))
                      : TruAgainPrimaryButton(
                          label: 'Verify OTP',
                          onPressed: () {
                            setState(() {
                              isLoading = true;
                            });
                            String otp = otpValues.join('');
                            if (otp.length == 6) {
                              authController.verifyOTP(otp, widget.login).then((value) {
                                setState(() {
                                  isLoading = false;
                                });
                              }).catchError((error) {
                                setState(() {
                                  isLoading = false;
                                });
                              });
                            } else {
                              setState(() {
                                isLoading = false;
                              });
                              showAppMessage('Error', 'Please enter a valid 6-digit OTP', isError: true);
                            }
                          },
                        ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Widget to build each OTP box
  Widget _buildOtpBox(int index) {
    return SizedBox(
      width: 45.w,
      child: TextField(
        controller: otpControllers[index],
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLength: 1,
        decoration: TruAgainUI.inputDecoration(
          contentPadding: EdgeInsets.symmetric(vertical: 14.h),
        ).copyWith(counterText: ''),
        onChanged: (value) {
          if (value.length == 1) {
            otpValues[index] = value;
            // Move to the next field automatically
            if (index < 5) {
              FocusScope.of(context).nextFocus();
            }
          } else if (value.isEmpty) {
            otpValues[index] = '';
            if (index > 0) {
              FocusScope.of(context).previousFocus();
            }
          }
        },
      ),
    );
  }
}
