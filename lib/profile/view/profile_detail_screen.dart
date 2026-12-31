// lib/profile/view/profile_detail_screen.dart

import 'dart:developer';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cupertino_date_picker_fork/flutter_cupertino_date_picker_fork.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl_phone_number_input/intl_phone_number_input.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/stripe/view/subscription_screen.dart';

import '../controller/profile_controller.dart';

class ProfileDetailScreen extends StatefulWidget {
  const ProfileDetailScreen({super.key});

  @override
  State<ProfileDetailScreen> createState() => _ProfileDetailScreenState();
}

class _ProfileDetailScreenState extends State<ProfileDetailScreen> {
  // Variables to store initial values
  String _initialFullName = "";
  String _initialEmail = "";
  String _initialAddress = "";
  String _initialCity = "";
  String _initialState = "";
  String _initialZipCode = "";
  String _initialDob = "";
  String _initialGender = "";
  String _initialSsn = "";
  var _SubStatus = "";
  bool _isSsnHidden = true;

  // Controllers
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  // Password is optional; handle with care
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final TextEditingController _stateController = TextEditingController();
  final TextEditingController _zipCodeController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _genderController = TextEditingController();
  final TextEditingController _ssnController = TextEditingController();

  // Remove _otpController from here

  final PhoneNumber _initialNumber = PhoneNumber(isoCode: 'PK');
  String phonecode = "+92";
  final ProfileController profileController = Get.find<ProfileController>();

  File? _imageFile; // To store the selected image
  final ImagePicker _picker = ImagePicker();
  bool isEmailVerified = false;
  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  bool get _hasChanges {
    return _imageFile != null ||
        _fullNameController.text.trim() != _initialFullName.trim() ||
        _addressController.text.trim() != _initialAddress.trim() ||
        _cityController.text.trim() != _initialCity.trim() ||
        _stateController.text.trim() != _initialState.trim() ||
        _zipCodeController.text.trim() != _initialZipCode.trim() ||
        _dobController.text.trim() != _initialDob.trim() ||
        _genderController.text.trim() != _initialGender.trim() ||
        _ssnController.text.trim() != _initialSsn.trim() ||
        _passwordController.text.trim().isNotEmpty;
  }

  @override
  void dispose() {
    _fullNameController.removeListener(_onFieldChanged);
    _passwordController.removeListener(_onFieldChanged);
    _addressController.removeListener(_onFieldChanged);
    _dobController.removeListener(_onFieldChanged);
    _genderController.removeListener(_onFieldChanged);
    _ssnController.removeListener(_onFieldChanged);
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _zipCodeController.dispose();
    _dobController.dispose();
    _genderController.dispose();
    _ssnController.dispose();

    super.dispose();
  }

  void _showOTPBottomSheet(BuildContext context, String verificationId) {
    // Define a local controller within the bottom sheet
    final TextEditingController localOtpController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: false, // Prevent dismissing by tapping outside
      enableDrag: false, // Prevent dismissing by dragging
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(20),
        ),
      ),
      builder: (context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Enter the 6-digit OTP",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text(
                "Code sent to +${phonecode.replaceAll('+', '')} ${_ssnController.text}",
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 20),
              PinCodeTextField(
                appContext: context,
                length: 6,
                obscureText: false,
                animationType: AnimationType.fade,
                pinTheme: PinTheme(
                  shape: PinCodeFieldShape.box,
                  borderRadius: BorderRadius.circular(5),
                  fieldHeight: 50,
                  fieldWidth: 40,
                  activeFillColor: Colors.white,
                  inactiveFillColor: Colors.grey[200],
                  selectedFillColor: Colors.white,
                  inactiveColor: Colors.grey,
                  activeColor: Colors.blue,
                  selectedColor: Colors.blue,
                ),
                animationDuration: const Duration(milliseconds: 300),
                enableActiveFill: true,
                controller: localOtpController,
                onCompleted: (value) {},
                onChanged: (value) {
                  print(value);
                },
                beforeTextPaste: (text) {
                  return true; // Allow paste
                },
              ),
              const SizedBox(height: 20),
              Obx(() => SizedBox(
                    width: double.infinity,
                    height: 44.h,
                    child: ElevatedButton(
                      onPressed: profileController.isLoading.value
                          ? null
                          : () {
                              String otp = localOtpController.text;
                              if (otp.length == 6) {
                                confirmPhoneNumber(verificationId, otp);
                                print("OTP Verified: $otp");
                              } else {
                                showTruAgainSnack(
                                  context,
                                  'Please enter the complete 6-digit OTP.',
                                  isError: true,
                                );
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryButtonColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                      child: profileController.isLoading.value
                          ? SizedBox(
                              width: 20.w,
                              height: 20.h,
                              child: const CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Text("Verify OTP"),
                    ),
                  )),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () {
                  Navigator.pop(context); // Close current bottom sheet
                  // Resend OTP
                  startPhoneVerification(phonecode + _ssnController.text);
                },
                child: Text(
                  "Didn't receive code? Resend",
                  style: TextStyle(
                    color: AppColors.primaryButtonColor,
                    fontSize: 14.sp,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<String> _showReauthDialog() async {
    String password = "";
    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Re-authenticate'),
          content: TextField(
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Current Password',
            ),
            onChanged: (value) {
              password = value;
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Cancel
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                if (password.isNotEmpty) {
                  Navigator.of(context).pop(); // Submit
                } else {
                  showTruAgainSnack(
                    context,
                    'Please enter your current password.',
                    isError: true,
                  );
                }
              },
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );
    return password;
  }

  @override
  void initState() {
    super.initState();

    // Initialize variables with user data, fallback to empty strings
    _initialFullName = profileController.userModel.value?.name ?? "";
    _initialEmail = profileController.userModel.value?.email ?? "";
    _initialAddress = profileController.userModel.value?.address ?? "";
    _initialDob = profileController.userModel.value?.dateOfBirth ?? "";
    _initialGender = profileController.userModel.value?.gender ?? "";
    _initialSsn = profileController.userModel.value?.SSN ?? "";
    // Set these values as initial text for the TextEditingControllers
    _fullNameController.text = _initialFullName;
    _emailController.text = _initialEmail;
    _addressController.text = _initialAddress;
    _initialCity = profileController.userModel.value?.city ?? "";
    _initialState = profileController.userModel.value?.state ?? "";
    _initialZipCode = profileController.userModel.value?.zipCode ?? "";
    _cityController.text = _initialCity;
    _stateController.text = _initialState;
    _zipCodeController.text = _initialZipCode;
    for (final field in [_cityController, _stateController, _zipCodeController]) {
      field.addListener(_onFieldChanged);
    }
    _dobController.text = _initialDob;
    _genderController.text = _initialGender;
    _ssnController.text = _initialSsn;
    _fullNameController.addListener(_onFieldChanged);
    _passwordController.addListener(_onFieldChanged);
    _addressController.addListener(_onFieldChanged);
    _dobController.addListener(_onFieldChanged);
    _genderController.addListener(_onFieldChanged);
    _ssnController.addListener(_onFieldChanged);
    isEmailVerified = FirebaseAuth.instance.currentUser!.emailVerified;
    setSubscriptionStatus();
  }

  /// Readable text for the raw status returned by the subscription check.
  String get _subscriptionStatusLabel {
    switch (_SubStatus.toLowerCase()) {
      case '':
        return 'Checking...';
      case 'nosubscription':
        // Members added by an admin are active without a payment record.
        return profileController.userModel.value?.isSubscribed == true
            ? 'Active'
            : 'No subscription';
      case 'error':
        return 'Could not check status';
      default:
        return _SubStatus[0].toUpperCase() + _SubStatus.substring(1);
    }
  }

  void setSubscriptionStatus() async {
    final tempSub = await profileController.getSubscriptionStatus();

    if (!mounted) return;
    setState(() {
      _SubStatus = tempSub;
    });
  }

  /// Pick image from gallery
  Future<void> _pickImage() async {
    log('in pick image');
    final XFile? image =
        await _picker.pickImage(source: ImageSource.gallery, imageQuality: 50);
    if (image != null) {
      if (!mounted) return; // Ensure widget is still mounted
      setState(() {
        _imageFile = File(image.path);
      });
    }
  }

  void startPhoneVerification(String phoneNumber) {
    profileController.verifyPhoneNumber(
      phoneNumber,
      (message) {
        print(
            message); // This will print if verification is completed automatically
        if (mounted) {
          showTruAgainSnack(context, message, isSuccess: true);
          _handleProfileUpdate();
        }
      },
      (error) {
        print(error); // Handle verification failed
        if (mounted) showTruAgainSnack(context, error, isError: true);
      },
      (verificationId) {
        // Save verificationId to use in code verification step
        if (mounted) {
          // Ensure widget is still mounted
          _showOTPBottomSheet(context, verificationId);
        }

        print('Code sent to $phoneNumber. Verification ID: $verificationId');
      },
      (verificationId) {
        print('Auto retrieval timeout: $verificationId');
        if (mounted) {
          showTruAgainSnack(
            context,
            'Auto retrieval timeout. Please enter OTP manually.',
          );
        }
      },
      // Increased timeout
    );
  }

  void confirmPhoneNumber(String verificationId, String smsCode) async {
    if (!mounted) return; // Ensure widget is still mounted

    Map<String, dynamic> result =
        await profileController.updatePhoneNumber(verificationId, smsCode);

    if (result['success']) {
      if (mounted) {
        showTruAgainSnack(context, result['message'], isSuccess: true);
        Navigator.pop(context); // Close the bottom sheet on success
        await _handleProfileUpdate(); // Call the profile update function
      }
    } else if (mounted) {
      showTruAgainSnack(context, result['message'], isError: true);
      // Don't close the bottom sheet on failure, allow user to try again
    }
  }

  Future<void> _handleProfileUpdate() async {
    if (!mounted) return;

    String fullName = _fullNameController.text.trim();
    String password = _passwordController.text.trim();
    String ssn = _ssnController.text.trim();
    String address = _addressController.text.trim();
    String city = _cityController.text.trim();
    String state = _stateController.text.trim();
    String zipCode = _zipCodeController.text.trim();
    String dateOfBirth = _dobController.text.trim();
    String gender = _genderController.text.trim();

    // Basic validation - SSN is optional but if provided must be 9 digits
    if (fullName.isEmpty ||
        address.isEmpty ||
        city.isEmpty ||
        state.isEmpty ||
        dateOfBirth.isEmpty ||
        gender.isEmpty) {
      showTruAgainSnack(
        context,
        'Please fill in all required fields.',
        isError: true,
      );
      return;
    }

    if (zipCode.length < 5) {
      showTruAgainSnack(
        context,
        'Enter a ZIP code with at least 5 characters.',
        isError: true,
      );
      return;
    }

    // Validate SSN if provided - must be exactly 9 digits
    if (ssn.isNotEmpty &&
        (ssn.length != 9 || !RegExp(r'^\d{9}$').hasMatch(ssn))) {
      showTruAgainSnack(
        context,
        'SSN must be exactly 9 digits (e.g., 123456789).',
        isError: true,
      );
      return;
    }

    // Check if sensitive fields (email or password) are being changed
    bool isPasswordChanged = password.isNotEmpty;
    bool needsReauth = isPasswordChanged;

    String currentPassword = '';
    if (needsReauth) {
      // Show reauthentication dialog and get current password
      currentPassword = await _showReauthDialog();
      if (currentPassword.isEmpty) {
        return; // User canceled
      }

      // Re-authenticate the user
      bool reauthSuccess =
          await profileController.reAuthenticate(currentPassword);
      if (!reauthSuccess) {
        if (mounted) {
          showTruAgainSnack(
            context,
            'Re-authentication failed. Please try again.',
            isError: true,
          );
        }
        return;
      }
    }

    // Proceed with the profile update
    await profileController.updateProfileAfterVerification(
      fullName: fullName,
   
      password: isPasswordChanged ? password : null,
      SSN: ssn,
      address: address,
      city: city,
      state: state,
      zipCode: zipCode,
      dateOfBirth: dateOfBirth,
      gender: gender,
      profileImage: _imageFile,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: const TruAgainAppBar(
        title: 'Edit Profile',
        backgroundColor: Colors.white,
      ),
      body: Obx(() {
        if (profileController.isLoading.value) {
          return const Center(
            child: CustomLoadingIndicator(size: 25),
          );
        }

        final user = profileController.userModel.value;
        final isSubscribed = user?.isSubscribed == true;

        return SingleChildScrollView(
          padding: EdgeInsets.all(16.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Navy Hero Header with Avatar
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(18.w),
                decoration: BoxDecoration(
                  color: AppColors.trustNavy,
                  borderRadius: BorderRadius.circular(18.r),
                ),
                child: Row(
                  children: [
                    Stack(
                      children: [
                        Container(
                          padding: EdgeInsets.all(2.5.w),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                              width: 2,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 34.r,
                            backgroundColor: const Color(0xFF1E3A6D),
                            backgroundImage: _imageFile != null
                                ? FileImage(_imageFile!)
                                : (user?.userAvatar != null &&
                                        user!.userAvatar.isNotEmpty &&
                                        !user.userAvatar
                                            .contains('via.placeholder.com')
                                    ? NetworkImage(user.userAvatar)
                                    : null) as ImageProvider?,
                            child: (_imageFile == null &&
                                    (user?.userAvatar == null ||
                                        user!.userAvatar.isEmpty ||
                                        user.userAvatar
                                            .contains('via.placeholder.com')))
                                ? Text(
                                    (user?.name.isNotEmpty ?? false)
                                        ? user!.name[0].toUpperCase()
                                        : 'U',
                                    style: TextStyle(
                                      fontSize: 22.sp,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: _pickImage,
                            child: Container(
                              padding: EdgeInsets.all(6.r),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.primaryButtonColor,
                                border: Border.all(
                                  color: AppColors.trustNavy,
                                  width: 2,
                                ),
                              ),
                              child: Icon(
                                Icons.camera_alt_outlined,
                                size: 14.sp,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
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
                                    color: TruAgainUI.gold,
                                  ),
                                  SizedBox(width: 4.w),
                                  Text(
                                    'PROFILE SETTINGS',
                                    style: TextStyle(
                                      fontSize: 10.sp,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.0,
                                      color: TruAgainUI.gold,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8.w,
                                  vertical: 2.h,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  isSubscribed
                                      ? 'ACTIVE MEMBER'
                                      : 'NO SUBSCRIPTION',
                                  style: TextStyle(
                                    fontSize: 9.5.sp,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 6.h),
                          Text(
                            user?.displayName ?? 'Your Name',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 19.sp,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: 3.h),
                          Text(
                            'Keep your legal name, address, and SSN up to date for credit bureau dispute letters.',
                            style: TextStyle(
                              fontSize: 11.5.sp,
                              color: const Color(0xFFCBD5E1),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16.h),

              // Section 1: Personal Information
              _ProfileSectionCard(
                icon: Icons.person_outline_rounded,
                title: 'Personal Information',
                subtitle: 'Your legal identity details used on generated letters.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInputField(
                      isRequired: true,
                      label: 'Full Legal Name',
                      initialValue: _initialFullName,
                      controller: _fullNameController,
                      icon: Icons.person_outline,
                    ),
                    _buildDobField(),
                    _buildGenderPicker(),
                    _buildSsnInputField(),
                  ],
                ),
              ),
              SizedBox(height: 14.h),

              // Section 2: Residential Address
              _ProfileSectionCard(
                icon: Icons.location_on_outlined,
                iconBg: TruAgainUI.goldBg,
                iconColor: TruAgainUI.goldText,
                title: 'Residential Address',
                subtitle:
                    'Current mailing address for credit bureau correspondence.',
                child: Column(
                  children: [
                    _buildInputField(
                      isRequired: true,
                      label: 'Street Address',
                      controller: _addressController,
                      icon: Icons.location_on_outlined,
                    ),
                    _buildInputField(
                      isRequired: true,
                      label: 'City',
                      controller: _cityController,
                      icon: Icons.location_city_outlined,
                    ),
                    _buildInputField(
                      isRequired: true,
                      label: 'State',
                      controller: _stateController,
                      icon: Icons.map_outlined,
                      hintText: 'For example IL',
                    ),
                    _buildInputField(
                      isRequired: true,
                      label: 'ZIP Code',
                      controller: _zipCodeController,
                      icon: Icons.markunread_mailbox_outlined,
                    ),
                  ],
                ),
              ),
              SizedBox(height: 14.h),

              // Section 3: Account & Membership
              _ProfileSectionCard(
                icon: Icons.credit_card_outlined,
                title: 'Account & Membership',
                subtitle: 'Verified login credentials and subscription plan.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInputField(
                      isRequired: true,
                      label: 'Email Address',
                      isReadOnly: true,
                      initialValue: _initialEmail,
                      controller: _emailController,
                      icon: Icons.email_outlined,
                    ),
                    _buildInputField(
                      isRequired: false,
                      label: 'New Password (leave empty to keep current)',
                      controller: _passwordController,
                      icon: Icons.lock_outline,
                      isPassword: true,
                      hintText: '********',
                    ),
                    SizedBox(height: 14.h),
                    const TruAgainFieldLabel('Subscription Status'),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: 14.w,
                        vertical: 12.h,
                      ),
                      decoration: BoxDecoration(
                        color: TruAgainUI.surfaceSoft,
                        border: Border.all(color: TruAgainUI.border),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _subscriptionStatusLabel,
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w700,
                                color: TruAgainUI.textPrimary,
                              ),
                            ),
                          ),
                          OutlinedButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const MembershipScreen(),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primaryButtonColor,
                              side: BorderSide(color: TruAgainUI.border),
                              padding: EdgeInsets.symmetric(
                                horizontal: 12.w,
                                vertical: 6.h,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                            ),
                            child: Text(
                              'View Plans',
                              style: TextStyle(
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 18.h),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: TruAgainUI.textPrimary,
                        side: BorderSide(color: TruAgainUI.border),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    flex: 2,
                    child: TruAgainPrimaryButton(
                      label: 'Save Changes',
                      isLoading: profileController.isLoading.value,
                      onPressed:
                          (profileController.isLoading.value || !_hasChanges)
                              ? null
                              : _handleProfileUpdate,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 28.h),
            ],
          ),
        );
      }),
    );
  }

  // Helper Method for Input Fields
  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required bool isRequired,
    String initialValue = "",
    bool isPassword = false,
    String hintText = '',
    bool isReadOnly = false, // New parameter to make the TextField read-only
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 16.h),
        Padding(
          padding: EdgeInsets.only(bottom: 5.0.r),
          child: RichText(
            text: TextSpan(
              text: label,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w400,
                color: Colors.black, // or your label color
              ),
              children: isRequired
                  ? [
                      TextSpan(
                        text: ' *',
                        style: TextStyle(
                          color: Colors.red,
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ]
                  : [],
            ),
          ),
        ),
        Container(
          padding: EdgeInsets.all(2.r),
          width: 1.sw,
          height: 48.h,
          child: TextField(
            controller: controller,
            obscureText: isPassword,
            readOnly: isReadOnly, // Disable input if isReadOnly is true
            decoration: InputDecoration(
              hintText: hintText,
              prefixIcon: Icon(icon),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.r),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // Helper Method for SSN Input Field
  Widget _buildSsnInputField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 16.h),
        Padding(
          padding: EdgeInsets.only(bottom: 5.0.r),
          child: Row(
            children: [
              Text(
                'SSN (optional)',
                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w400),
              ),
            ],
          ),
        ),
        Container(
          padding: EdgeInsets.all(2.r),
          width: 1.sw,
          height: 48.h,
          child: TextField(
            controller: _ssnController,
            keyboardType: TextInputType.number, // Only allow numeric input
            maxLength: 9, // Limit to 9 characters
            obscureText: _isSsnHidden,
            decoration: InputDecoration(
              hintText: 'Enter 9 digits (e.g., 123456789)',
              prefixIcon: const Icon(Icons.badge_outlined),
              suffixIcon: IconButton(
                tooltip: _isSsnHidden ? 'Show SSN' : 'Hide SSN',
                icon: Icon(_isSsnHidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _isSsnHidden = !_isSsnHidden),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.r),
              ),
              counterText: "", // Remove the character counter display
            ),
          ),
        ),
      ],
    );
  }

  // Helper Method for Gender Picker
  Widget _buildGenderPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 16.h),
        Padding(
          padding: EdgeInsets.only(bottom: 5.0.r),
          child: Row(
            children: [
              Text(
                'Select Gender',
                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w400),
              ),
              Text(
                ' *',
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w400,
                  color: Colors.red,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          width: 1.sw,
          height: 50.h,
          child: DropdownButtonFormField<String>(
            value: _genderController.text.isNotEmpty
                ? _genderController.text
                : null,
            items: ['Male', 'Female', 'Other'].map((String value) {
              return DropdownMenuItem<String>(
                value: value,
                child: Text(value, style: TextStyle(fontSize: 14.sp)),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                _genderController.text = value ?? '';
              });
            },
            decoration: InputDecoration(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.r),
              ),
              hintText: 'Select Gender',
              hintStyle:
                  TextStyle(fontSize: 10.sp, fontWeight: FontWeight.w400),
              // suffixIcon: const Icon(Icons.arrow_drop_down),
            ),
          ),
        ),
      ],
    );
  }

  // Helper Method for Date of Birth Field
  Widget _buildDobField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 16.h),
        Padding(
          padding: EdgeInsets.only(bottom: 5.0.r),
          child: Row(
            children: [
              Text(
                'Date of Birth',
                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w400),
              ),
              Text(
                ' *',
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w400,
                  color: Colors.red,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          width: 1.sw,
          height: 48.h,
          child: GestureDetector(
            onTap: () {
              DatePicker.showDatePicker(
                context,
                pickerMode: DateTimePickerMode.date,
                minDateTime: DateTime(1900, 1, 1),
                maxDateTime: DateTime.now(),
                initialDateTime: DateTime.now(),
                dateFormat: 'MM/dd/yyyy',
                onConfirm: (date, List<int> indexes) {
                  if (!mounted) return; // Ensure widget is still mounted
                  setState(() {
                    _dobController.text =
                        "${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}/${date.year.toString().substring(2)}";
                  });
                },
              );
            },
            child: AbsorbPointer(
              child: TextField(
                controller: _dobController,
                decoration: TruAgainUI.inputDecoration(
                  hintText: 'Select your date of birth',
                  suffixIcon: const Icon(Icons.calendar_today_outlined),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileSectionCard extends StatelessWidget {
  final IconData icon;
  final Color? iconBg;
  final Color? iconColor;
  final String title;
  final String subtitle;
  final Widget child;

  const _ProfileSectionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
    this.iconBg,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: TruAgainUI.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36.w,
                height: 36.w,
                decoration: BoxDecoration(
                  color: iconBg ?? TruAgainUI.blueBg,
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(
                  icon,
                  size: 18.sp,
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
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w700,
                        color: TruAgainUI.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        color: TruAgainUI.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Divider(height: 1, color: TruAgainUI.border),
          child,
        ],
      ),
    );
  }
}
