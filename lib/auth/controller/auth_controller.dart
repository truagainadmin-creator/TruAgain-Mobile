import 'dart:developer';
import 'dart:io';
import 'dart:typed_data';
import 'package:truagain/common/app_data.dart';
import 'package:truagain/common/app_message.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:truagain/auth/services/phone_account.dart';
import 'package:truagain/auth/services/referral_check.dart';
import 'package:truagain/auth/view/login_phone.dart';
import 'package:truagain/auth/view/otp_screen.dart';
import 'package:truagain/auth/view/combined_signup.dart';
import 'package:truagain/auth/view/auth_page.dart';
import 'package:truagain/profile/controller/profile_controller.dart';
import 'package:truagain/referal/view/deep_linking/deep_linking_utills.dart';
import 'package:truagain/referal/view/deep_linking/deferred_deep_linking.dart';

import '../../common/custom_loading_indicator.dart';
import '../../common/validators.dart';
import '../../referal/view/deep_linking/deep_linking_service.dart';
import '../model/User_model.dart';

class AuthController extends GetxController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  FirebaseAuth _auth = FirebaseAuth.instance;
  var verificationId = ''.obs;
  var phoneCode = ''.obs;
  var phoneNumber = ''.obs;
  Rxn<bool> isLoading = Rxn<bool>(false);

  /// Record for a new member, with the join date in the format the website uses.
  Map<String, dynamic> _newMemberRecord(UserModel member) => {
        ...member.toMap(),
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      };

  Widget wrongPassEmail(String erro) {
    return AlertDialog(
      icon: const Icon(Icons.error),
      content: Text(erro),
    );
  }

  void signUserUp(
      String email, String password, String name, BuildContext context) async {
    if (email.isEmpty || password.isEmpty) {
      print('empty email or pass');
      wrongPassEmail('Please Fill All Fields');
      return; // Exit function if fields are empty
    }

    // Email pattern validation
    bool isEmailValid = isValidEmail(email);
    if (!isEmailValid) {
      print('Invalid email format');
      wrongPassEmail('Invalid Email Format');
      return; // Exit function if email format is invalid
    }

    // Password length validation
    if (password.length < 6) {
      print('Password must be at least 6 characters long');
      wrongPassEmail('Password must be at least 6 characters long');
      return; // Exit function if password is too short
    }

    showDialog(
        context: context,
        builder: (context) {
          return Center(
            child: CustomLoadingIndicator(size: 25.w),
          );
        });

    try {
      UserCredential userCredential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      UserModel? userModel;
      userModel = UserModel(
        id: userCredential.user!.uid,
        name: '',
        email: userCredential.user!.email!,
      );

      await _firestore
          .collection('users')
          .doc(userCredential.user!.uid)
          .set(_newMemberRecord(userModel));

      Navigator.pop(context);

      wrongPassEmail('Signed Up Successfully');
    } on FirebaseAuthException catch (e) {
      Navigator.pop(context);

      log(e.code);
      if (e.code == 'invalid-credential') {
        wrongPassEmail('Incorrect Email & Password');
      } else {
        wrongPassEmail(e.code.replaceAllMapped('-', (match) => ' '));
      }
    }
  }

  Future<void> signUpWithPhone(String phonenumber, String phonecode) async {
    log('Attempting to verify phone number: $phonenumber and code: $phonecode');
    try {
      // Check if user is already authenticated with phone
      final currentUser = _auth.currentUser;
      if (currentUser != null && currentUser.phoneNumber != null) {
        // Check if this is the same phone number
        final formattedPhoneNumber = phonecode + phonenumber;
        if (currentUser.phoneNumber == formattedPhoneNumber) {
          // User is already authenticated with this phone number
          // Check if they have completed registration
          final userDoc = await _firestore.collection('users').doc(currentUser.uid).get();
          if (userDoc.exists) {
            // User already exists in Firestore, redirect to login
            showAppMessage('Account Exists', 'This phone number is already registered. Please login instead.');
            Get.to(() => const LoginPhoneScreen());
            return;
          } else {
            // User is authenticated but hasn't completed signup - let them continue
            log('User already authenticated with this phone, continuing signup...');
            this.phoneCode.value = phonecode;
            this.phoneNumber.value = phonenumber;
            Get.to(const OtpScreen(login: false));
            return;
          }
        } else {
          // Different phone number - sign out first
          log('Different phone number detected, signing out previous session');
          await _auth.signOut();
        }
      }

      log('verifying...');
      await _auth.verifyPhoneNumber(
        phoneNumber: phonecode + phonenumber,
        timeout: const Duration(seconds: 60), // Increased timeout
        verificationCompleted: (PhoneAuthCredential credential) async {
          log('Verification completed with credential: $credential');
          try {
            // First sign in with the credential
            await _auth.signInWithCredential(credential);
            log('User signed in automatically.');

            // The login id belongs to the full number with its country code, so
            // the same number in two countries is never treated as one member.
            final userDoc = await _firestore
                .collection('users')
                .doc(_auth.currentUser!.uid)
                .get();

            // If this is an existing user trying to sign up again
            if (userDoc.exists) {
              showAppMessage('Account Exists', 'This phone number is already registered. Please login instead.');
              // Sign out from the current session
              await _auth.signOut();
              // Redirect to login screen
              Get.offAll(() => const LoginPhoneScreen(),
                  predicate: (_) => false);
              return;
            }

            // For new users, continue with registration
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(
                'registration_started', DateTime.now().toIso8601String());

             // Since we already checked if the user exists in the Firestore collection before,
             // we can assume this is a new user registration
             Get.to(() => const CombinedSignUpScreen());
          } catch (e) {
            log('Automatic sign-in failed: $e');
            showAppMessage('Error', 'Automatic sign-in failed. Please try again.', isError: true);
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          log('Verification Failed: ${e.code} - ${e.message}');
          showAppMessage('Error', e.message ?? 'Phone verification failed', isError: true);
        },
        codeSent: (String verificationId, int? resendToken) {
          log('Code sent. Verification ID: $verificationId');
          this.verificationId.value = verificationId;
          showAppMessage('OTP Sent', 'Please check your phone for the OTP');
          this.phoneCode.value = phonecode;
          this.phoneNumber.value = phonenumber;
          Get.to(const OtpScreen(login: false));
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          log('Code auto-retrieval timeout. Verification ID: $verificationId');
          this.verificationId.value = verificationId;
          log('OTP auto-retrieval timed out');
        },
      );
    } catch (e) {
      log('Error during phone sign-up: $e');
      showAppMessage('Error', 'Failed to sign up with phone. Please try again.', isError: true);
    }
  }

  // Function to verify the OTP
  Future<void> verifyOTP(String otpCode, bool login) async {
    try {
      log('Verifying OTP: $otpCode, login: $login');

      // Validate OTP length
      if (otpCode.length != 6) {
        showAppMessage('Error', 'Please enter a valid 6-digit OTP', isError: true);
        return;
      }

      // Do NOT reset Firebase Auth here for signup flow to maintain session continuity
      // Only reset for login if needed
      if (login) {
        await _resetFirebaseAuth();
      }

      log('Setting up credentials with verification ID: ${verificationId.value}');

      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: verificationId.value,
        smsCode: otpCode,
      );

      // Sign in with the credential
      log('Attempting to sign in with credential');
      final userCredential = await _auth.signInWithCredential(credential);
      final user = userCredential.user;
      log('Sign in successful, user: ${user?.uid}');

      // Force refresh auth state to ensure UI updates properly
      await forceRefreshAuthState();

      String? uid = await getUidFromClipboard();
      if (uid != null) {
        await deferredDeepLinkHandler(uid, true);
      }

      if (user != null) {
        // Check if user exists in Firestore
        final userDoc =
            await _firestore.collection('users').doc(user.uid).get();
        log('User document exists: ${userDoc.exists}');

        if (login) {
          // Login flow
          if (userDoc.exists) {
            // Get Firebase auth token, print it and save to shared preferences
            final authToken = await user.getIdToken();


            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('authToken', authToken ?? '');
            log('Auth token saved to shared preferences');

            // User exists, go to home screen
            showAppMessage('Success', 'Logged in successfully');

            // Force refresh the profile controller to load the correct user data
            final profileController = Get.find<ProfileController>();
            await profileController.fetchUser();

            // Process any deferred deep links after successful login
            try {
              final deepLinkingService = Get.find<DeepLinkingService>();
              await deepLinkingService.processDeferredLinks();
            } catch (e) {
              log('Error processing deferred links after login: $e');
            }

            Get.offAll(() => const AuthPage(), predicate: (_) => false);
          } else {
            // User doesn't exist in database yet
            showAppMessage('Error', 'Account not found. Please sign up first.', isError: true);
            // Sign out since the account doesn't exist in our database
            await _auth.signOut();
            Get.offAll(() => const CombinedSignUpScreen(), predicate: (_) => false);
          }
        } else {
          // Signup flow
          if (userDoc.exists) {
            // User already exists, redirect to login
            showAppMessage('Account Exists', 'This phone number is already registered. Please login instead.');
            await _auth.signOut();
            Get.offAll(() => const LoginPhoneScreen(), predicate: (_) => false);
           } else {
             // New user, go to combined signup screen
             showAppMessage('Success', 'Phone number verified successfully');
             Get.to(() => const CombinedSignUpScreen());
           }
        }
      }
    } catch (e) {
      log('OTP verification error: $e');
      showAppMessage('Error', 'Invalid OTP or Verification Failed', isError: true);
    }
  }

  Future<void> loginSignUpWithPhone(
      String phoneCode, String phoneNumber) async {
    log('Login attempt with phone: $phoneNumber and code: $phoneCode');
    try {
      final fullPhoneNumber = phoneCode + phoneNumber;

      // Reset Firebase Auth completely
      await _resetFirebaseAuth();

      // // Check if the user exists in Firestore
      // final userDocs = await _firestore
      //     .collection('users')
      //     .where('phoneNumber', isEqualTo: phoneNumber)
      //     .get();

      // // If user does not exist, show an error message and redirect to signup
      // if (userDocs.docs.isEmpty) {
      //   showAppMessage('Account Not Found', 'No account found with this phone number. Please sign up first.');
      //   Get.to(() => const SignUpScreen());
      //   return;
      // }

      // // Check if the user exists but has incomplete registration
      // bool hasIncompleteRegistration = false;
      // for (final doc in userDocs.docs) {
      //   final userData = doc.data();
      //   if (userData['email'] == null || userData['email'] == '') {
      //     hasIncompleteRegistration = true;
      //     break;
      //   }
      // }

      // if (hasIncompleteRegistration) {
      //   // User exists but registration is incomplete
      //   log('Found user with incomplete registration');
      //   showAppMessage('Registration Incomplete', 'Please complete your account setup by adding an email and password');
      //   this.phoneCode.value = phoneCode;
      //   this.phoneNumber.value = phoneNumber;
      // }

      // Proceed with the phone authentication flow - always require OTP
      await _auth.verifyPhoneNumber(
        phoneNumber: fullPhoneNumber,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) async {
          try {
            await _auth.signInWithCredential(credential);

            // Even with automatic verification, ensure user exists in database
            final user = _auth.currentUser;
            if (user != null) {
              final userDoc =
                  await _firestore.collection('users').doc(user.uid).get();

              if (userDoc.exists) {
                showAppMessage('Success', 'Logged in automatically');
                Get.offAll(() => const AuthPage());
              } else {
                // User authenticated but no Firestore record exists
                showAppMessage('Error', 'Account information missing. Please sign up first.', isError: true);
                await _auth.signOut();
                Get.offAll(() => const CombinedSignUpScreen());
              }
            }
          } catch (e) {
            log('Automatic login failed: $e');
            showAppMessage('Error', 'Automatic login failed. Please try again.', isError: true);
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          log('Login verification failed: ${e.code} - ${e.message}');
          showAppMessage('Error', e.message ?? 'Phone verification failed', isError: true);
        },
        codeSent: (String verificationId, int? resendToken) {
          this.verificationId.value = verificationId;
          this.phoneCode.value = phoneCode;
          this.phoneNumber.value = phoneNumber;
          showAppMessage('OTP Sent', 'Please check your phone for the OTP');
          Get.to(() => const OtpScreen(login: true));
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          this.verificationId.value = verificationId;
          log('OTP auto-retrieval timed out');
        },
      );
    } catch (e) {
      log('Error during phone login: $e');
      showAppMessage('Error', 'Failed to log in. Please try again.', isError: true);
    }
  }

  // Future<void> loginVerifyOTP(String otpCode, bool login) async {
  //   try {
  //     PhoneAuthCredential credential = PhoneAuthProvider.credential(
  //       verificationId: verificationId.value,
  //       smsCode: otpCode,
  //     );
  //     await _auth.signInWithCredential(credential);
  //     showAppMessage('Success', 'Phone number verified successfully');
  //     Get.offAll(CustomNavBar());
  //   } catch (e) {
  //     showAppMessage('Error', 'Invalid OTP or Verification Failed');
  //   }
  // }

  Future<void> resetPassword(
      String email, String newPassword, String resetCode) async {
    try {
      await FirebaseAuth.instance
          .confirmPasswordReset(code: resetCode, newPassword: newPassword);
    } catch (e) {
      print('Error resetting password: $e');
    }
  }

  Future<void> storeMembershipAgreement(
      Map<String, dynamic> agreementData) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Store each field separately for easier retrieval
      await prefs.setString('agreement_name', agreementData['name'] ?? '');
      await prefs.setString(
          'agreement_signature', agreementData['signature'] ?? '');
      await prefs.setString('agreement_date', agreementData['date'] ?? '');
      await prefs.setBool(
          'agreement_accepted', agreementData['accepted'] ?? false);

      // Store local file paths (new fields)
      await prefs.setString('agreement_local_signature_path',
          agreementData['localSignaturePath'] ?? '');
      await prefs.setString(
          'agreement_local_pdf_path', agreementData['localPdfPath'] ?? '');

      // Store Firebase URLs (will be empty initially, filled after upload)
      await prefs.setString('agreement_signature_image_url',
          agreementData['signatureImageUrl'] ?? '');
      await prefs.setString(
          'agreement_pdf_url', agreementData['agreementPdfUrl'] ?? '');

      log('Membership agreement stored locally with local PDF path: ${agreementData['localPdfPath']}');
    } catch (e) {
      log('Error storing membership agreement: $e');
    }
  }

  Future<Map<String, dynamic>> getMembershipAgreement() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      return {
        'name': prefs.getString('agreement_name') ?? '',
        'signature': prefs.getString('agreement_signature') ?? '',
        'date': prefs.getString('agreement_date') ?? '',
        'accepted': prefs.getBool('agreement_accepted') ?? false,
        'localSignaturePath':
            prefs.getString('agreement_local_signature_path') ?? '',
        'localPdfPath': prefs.getString('agreement_local_pdf_path') ?? '',
        'signatureImageUrl':
            prefs.getString('agreement_signature_image_url') ?? '',
        'agreementPdfUrl': prefs.getString('agreement_pdf_url') ?? '',
      };
    } catch (e) {
      log('Error retrieving membership agreement: $e');
      return {
        'name': '',
        'signature': '',
        'date': '',
        'accepted': false,
        'localSignaturePath': '',
        'localPdfPath': '',
        'signatureImageUrl': '',
        'agreementPdfUrl': '',
      };
    }
  }

  Future<void> clearMembershipAgreement() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.remove('agreement_name');
      await prefs.remove('agreement_signature');
      await prefs.remove('agreement_date');
      await prefs.remove('agreement_accepted');
      await prefs.remove('agreement_local_signature_path');
      await prefs.remove('agreement_local_pdf_path');
      await prefs.remove('agreement_signature_image_url');
      await prefs.remove('agreement_pdf_url');

      log('Membership agreement data cleared from local storage');
    } catch (e) {
      log('Error clearing membership agreement: $e');
    }
  }

  Future<bool> hasMembershipAgreement() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool('agreement_accepted') ?? false;
    } catch (e) {
      log('Error checking membership agreement: $e');
      return false;
    }
  }

  /// Upload local PDF file to Firebase Storage and return download URL
  Future<String?> uploadLocalPdfToFirebase(
      String localPdfPath, String userId) async {
    try {
      final File pdfFile = File(localPdfPath);
      if (!await pdfFile.exists()) {
        log('Local PDF file does not exist: $localPdfPath');
        return null;
      }

      final Uint8List pdfBytes = await pdfFile.readAsBytes();
      final String fileName = '${userId}_membership_agreement.pdf';
      final Reference storageRef =
          FirebaseStorage.instance.ref().child('agreements').child(fileName);

      final UploadTask uploadTask = storageRef.putData(pdfBytes);
      final TaskSnapshot snapshot = await uploadTask;
      final String downloadUrl = await snapshot.ref.getDownloadURL();

      log('PDF uploaded to Firebase Storage: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      log('Error uploading PDF to Firebase Storage: $e');
      return null;
    }
  }

  /// Upload local signature image to Firebase Storage and return download URL
  Future<String?> uploadLocalSignatureToFirebase(
      String localSignaturePath, String userId) async {
    try {
      final File signatureFile = File(localSignaturePath);
      if (!await signatureFile.exists()) {
        log('Local signature file does not exist: $localSignaturePath');
        return null;
      }

      final Uint8List signatureBytes = await signatureFile.readAsBytes();
      final String fileName = '${userId}_signature.png';
      final Reference storageRef =
          FirebaseStorage.instance.ref().child('signatures').child(fileName);

      final UploadTask uploadTask = storageRef.putData(signatureBytes);
      final TaskSnapshot snapshot = await uploadTask;
      final String downloadUrl = await snapshot.ref.getDownloadURL();

      log('Signature uploaded to Firebase Storage: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      log('Error uploading signature to Firebase Storage: $e');
      return null;
    }
  }

  /// Clean up local agreement files
  Future<void> cleanupLocalAgreementFiles() async {
    try {
      final membershipAgreement = await getMembershipAgreement();
      final String localPdfPath = membershipAgreement['localPdfPath'] ?? '';
      final String localSignaturePath =
          membershipAgreement['localSignaturePath'] ?? '';

      if (localPdfPath.isNotEmpty) {
        final File pdfFile = File(localPdfPath);
        if (await pdfFile.exists()) {
          await pdfFile.delete();
          log('Local PDF file deleted: $localPdfPath');
        }
      }

      if (localSignaturePath.isNotEmpty) {
        final File signatureFile = File(localSignaturePath);
        if (await signatureFile.exists()) {
          await signatureFile.delete();
          log('Local signature file deleted: $localSignaturePath');
        }
      }
    } catch (e) {
      log('Error cleaning up local agreement files: $e');
    }
  }

  Future<void> linkEmailAndPassword(
      String typedEmail, String password, String name, BuildContext context) async {
    final email = typedEmail.trim().toLowerCase();
    if (email.isEmpty || password.isEmpty || name.isEmpty) {
      showAppMessage('Error', 'Please fill in all the fields', isError: true);
      return;
    }

    bool isEmailValid = isValidEmail(email);
    if (!isEmailValid) {
      showAppMessage('Error', 'Invalid email format', isError: true);
      return;
    }

    if (password.length < 6) {
      showAppMessage('Error', 'Password must be at least 6 characters long', isError: true);
      return;
    }

    showDialog(
        context: context,
        builder: (context) {
          return const Center(
              child: CustomLoadingIndicator(
            size: 40,
          ));
        });

    try {
      User? currentUser = _auth.currentUser;
      
      if (currentUser == null) {
        Navigator.pop(context);
        showAppMessage('Error', 'No authenticated user found. Please verify your phone number first.', isError: true);
        return;
      }

      log('Current user ID: ${currentUser.uid}');
      log('Current user phone: ${currentUser.phoneNumber}');
      log('Current providers: ${currentUser.providerData.map((e) => e.providerId).toList()}');

      // Check the agreement first, so nothing is saved when it is missing
      final membershipAgreement = await getMembershipAgreement();
      if (!membershipAgreement['accepted']) {
        Navigator.pop(context);
        showAppMessage('Error', 'Membership agreement is required. Please sign the agreement first.', isError: true);
        return;
      }

      final hasEmailProvider = currentUser.providerData
          .any((info) => info.providerId == 'password');
      if (!hasEmailProvider) {
        // Firebase refuses an email that another account already uses
        await currentUser.linkWithCredential(
          EmailAuthProvider.credential(email: email, password: password),
        );
      } else if (currentUser.email?.toLowerCase() == email) {
        // An earlier try stopped after this step, so carry on with the
        // password typed now
        await currentUser.updatePassword(password);
      } else {
        Navigator.pop(context);
        showAppMessage('Error', 'You already started signing up with ${currentUser.email}. Please use that email to finish.', isError: true);
        return;
      }

      // Store local paths for later upload
      final localPdfPath = membershipAgreement['localPdfPath'] ?? '';
      final localSignaturePath =
          membershipAgreement['localSignaturePath'] ?? '';

      // Check for pending referral code
      final prefs = await SharedPreferences.getInstance();
      final pendingReferralCode = prefs.getString('pending_referral_code');
      String? referredBy;

      if (pendingReferralCode != null && pendingReferralCode.isNotEmpty) {
        referredBy = await findReferrerId(pendingReferralCode);
      }

      // Upload the signed agreement before saving the profile. If this fails,
      // the member can press sign up again and carry on from here.
      String? agreementPdfUrl;
      String? signatureImageUrl;

      if (localPdfPath.isNotEmpty) {
        agreementPdfUrl =
            await uploadLocalPdfToFirebase(localPdfPath, currentUser.uid);
        if (agreementPdfUrl == null) {
          Navigator.pop(context);
          showAppMessage('Error', 'Failed to upload agreement PDF. Please try again.', isError: true);
          return;
        }
      }

      if (localSignaturePath.isNotEmpty) {
        signatureImageUrl = await uploadLocalSignatureToFirebase(
            localSignaturePath, currentUser.uid);
        if (signatureImageUrl == null) {
          Navigator.pop(context);
          showAppMessage('Error', 'Failed to upload signature. Please try again.', isError: true);
          return;
        }
      }

      // Update agreement data with Firebase URLs
      final updatedAgreementData =
          Map<String, dynamic>.from(membershipAgreement);
      if (agreementPdfUrl != null) {
        updatedAgreementData['agreementPdfUrl'] = agreementPdfUrl;
      }
      if (signatureImageUrl != null) {
        updatedAgreementData['signatureImageUrl'] = signatureImageUrl;
      }

      final userModel = UserModel(
        id: currentUser.uid,
        name: name,
        email: email,
        phoneNumber: phoneNumber.value,
        phoneCode: phoneCode.value,
        membershipAgreement: updatedAgreementData,
        agreementPdfUrl: agreementPdfUrl,
        referredBy: referredBy,
      );

      await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .set(_newMemberRecord(userModel));

      // Clean up local files after successful upload
      await cleanupLocalAgreementFiles();

      // Clear registration tracking since it's now complete
      await prefs.remove('registration_started');
      await prefs.remove('pending_referral_code');

      // Clear membership agreement data after successful account creation
      await clearMembershipAgreement();

      Navigator.pop(context); // Close loading dialog
      showAppMessage('Success', 'Account created successfully!');
      Get.offAll(const AuthPage());
    } on FirebaseAuthException catch (e) {
      Navigator.pop(context);
      showAppMessage('Error', e.code == 'email-already-in-use'
            ? 'This email is already registered with another account.'
            : e.message ?? 'An error occurred during linking', isError: true);
    } catch (e) {
      // Catch any other errors (network, Firestore, etc.)
      Navigator.pop(context);
      log('Unexpected error during signup: $e');
      showAppMessage('Error', 'An unexpected error occurred. Please try again.', isError: true);
    }
  }

  void _showSafeFeedback(String message, {bool isError = true}) {
    final ctx = Get.context;
    if (ctx != null) {
      final messenger = ScaffoldMessenger.maybeOf(ctx);
      if (messenger != null) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor:
                  isError ? const Color(0xFFDC2626) : const Color(0xFF059669),
              behavior: SnackBarBehavior.floating,
            ),
          );
        return;
      }
    }
    log('${isError ? "Error" : "Info"}: $message');
  }

  String _mapAuthErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No account found with this email. Please create an account.';
      case 'wrong-password':
        return 'Incorrect password. Please check your password and try again.';
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return 'Incorrect email or password. Please try again.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled. Please contact support.';
      case 'too-many-requests':
        return 'Too many failed login attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      default:
        return e.message ?? 'An error occurred during login.';
    }
  }

  Future<void> loginWithEmailAndPassword(
    String email,
    String password, {
    Function(String error)? onError,
  }) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || password.isEmpty) {
      const msg = 'Email and password cannot be empty.';
      onError?.call(msg);
      if (onError == null) _showSafeFeedback(msg);
      isLoading.value = false;
      return;
    }
    try {
      // Reset Firebase Auth completely
      await _resetFirebaseAuth();
      await _auth.signInWithEmailAndPassword(
          email: trimmedEmail, password: password);
      log('Login successful for email: $trimmedEmail');

      // Get Firebase auth token and save to shared preferences
      if (_auth.currentUser != null) {
        final authToken = await _auth.currentUser!.getIdToken();

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('authToken', authToken ?? '');
        log('Auth token saved to shared preferences');
      }

      try {
        log('Fetching user data...');
        DocumentSnapshot userDoc = await _firestore
            .collection('users')
            .doc(_auth.currentUser!.uid)
            .get();

        if (userDoc.exists) {
          log('User document exists, mapping data...');
          UserModel userModel =
              UserModel.fromMap(userDoc.data() as Map<String, dynamic>);
          log('User model created: ${userModel.toString()}');
          _showSafeFeedback('Logged in successfully', isError: false);

          // Process any deferred deep links after successful login
          try {
            final deepLinkingService = Get.find<DeepLinkingService>();
            await deepLinkingService.processDeferredLinks();
          } catch (e) {
            log('Error processing deferred links after email login: $e');
          }

          isLoading.value = false;
          Get.offAll(() => const AuthPage());
        } else {
          log('User document does not exist for UID: ${_auth.currentUser!.uid}');
          const msg =
              'Your sign-up was not finished. Please verify your phone number again to complete it.';
          onError?.call(msg);
          if (onError == null) _showSafeFeedback(msg);
          await _auth.signOut();
        }
      } catch (e) {
        log('Error fetching user data: $e');
        const msg =
            'Something went wrong while fetching your data. Please try again.';
        onError?.call(msg);
        if (onError == null) _showSafeFeedback(msg);
        await _auth.signOut();
      }
    } on FirebaseAuthException catch (e) {
      log('FirebaseAuthException on login: ${e.code} - ${e.message}');
      final msg = _mapAuthErrorMessage(e);
      onError?.call(msg);
      if (onError == null) _showSafeFeedback(msg);
    } catch (e) {
      log('Unexpected error during login: $e');
      const msg = 'Unexpected error during login. Please try again.';
      onError?.call(msg);
      if (onError == null) _showSafeFeedback(msg);
    }
  }

  /// Send password reset email to the user who forgot their password
  Future<void> forgotPassword(
    String email, {
    Function(String message)? onSuccess,
    Function(String error)? onError,
  }) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty) {
      const msg = 'Email cannot be empty.';
      onError?.call(msg);
      if (onError == null) _showSafeFeedback(msg);
      return;
    }

    // Email pattern validation
    bool isEmailValid = isValidEmail(trimmedEmail);
    if (!isEmailValid) {
      const msg = 'Please enter a valid email address.';
      onError?.call(msg);
      if (onError == null) _showSafeFeedback(msg);
      return;
    }

    try {
      await _auth.sendPasswordResetEmail(email: trimmedEmail);
      const msg = 'Password reset email sent. Please check your inbox.';
      onSuccess?.call(msg);
      if (onSuccess == null) _showSafeFeedback(msg, isError: false);
    } catch (e) {
      log('Error sending password reset email: $e');
      const msg = 'Failed to send password reset email. Please try again.';
      onError?.call(msg);
      if (onError == null) _showSafeFeedback(msg);
    }
  }

  // Add a new method to force refresh the auth state
  Future<void> forceRefreshAuthState() async {
    log('Forcing auth state refresh');
    try {
      // Get current user
      final currentUser = _auth.currentUser;

      if (currentUser != null) {
        // Try to refresh the token
        await currentUser.reload();
        log('User reloaded: ${currentUser.uid}');
      }

      // Cancel and restart all auth listeners
      final stateListener = _auth.authStateChanges().listen((user) {
        log('Auth state changed: ${user?.uid ?? 'null'}');
      });
      await stateListener.cancel();

      // Force UI update through Get
      update();
    } catch (e) {
      log('Error refreshing auth state: $e');
    }
  }

  // Method to clear app cache and shared preferences
  Future<void> clearAppCache() async {
    log('Clearing app cache and preferences');
    try {
      // Clear shared preferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      log('Shared preferences cleared');
      // The report also stays in memory, where the next member would see it
      await AppData.shared.clearCreditReportData();

      // Clear the app's temp and cache directories
      final tempDir = await getTemporaryDirectory();
      if (tempDir.existsSync()) {
        tempDir.listSync().forEach((FileSystemEntity entity) {
          try {
            if (entity.existsSync()) {
              entity.deleteSync(recursive: true);
            }
          } catch (e) {
            log('Error deleting cache file: $e');
          }
        });
        log('Temp directory cleared');
      }

      // Clear application documents directory (be careful with this)
      final appDocDir = await getApplicationDocumentsDirectory();
      if (appDocDir.existsSync()) {
        // Only delete cache-related files, not all documents
        final cacheFiles = appDocDir.listSync().where((entity) =>
            entity.path.contains('cache') ||
            entity.path.contains('firebase') ||
            entity.path.contains('auth'));

        for (var entity in cacheFiles) {
          try {
            if (entity.existsSync()) {
              entity.deleteSync(recursive: true);
            }
          } catch (e) {
            log('Error deleting document cache: $e');
          }
        }
        log('Document cache cleared');
      }

      log('App cache cleared successfully');
    } catch (e) {
      log('Error clearing cache: $e');
    }
  }

  // Complete reset of Firebase Auth state with cache clearing
  Future<void> _resetFirebaseAuth() async {
    log('Performing Firebase Auth reset');

    try {
      // Clear app cache first
      await clearAppCache();

      // Sign out any current user
      if (_auth.currentUser != null) {
        await _auth.signOut();
      }

      // Instead of deleting the app (which causes errors), create a fresh FirebaseAuth instance
      _auth = FirebaseAuth.instance;

      // Force refresh all listeners
      _auth.authStateChanges();
      _auth.idTokenChanges();
      _auth.userChanges();

      log('Firebase Auth reset complete');
    } catch (e) {
      log('Error during Firebase Auth reset: $e');
    }
  }

  // Modify the logOut method to use _resetFirebaseAuth
  void logOut() async {
    try {
      log('Starting logout process with complete reset');

      // Store current user ID to check in case it persists
      final String? currentUserId = _auth.currentUser?.uid;

      // Clear membership agreement data on logout
      // await clearMembershipAgreement();

      // Complete Firebase Auth reset
      await _resetFirebaseAuth();

      // Double-check if same user is still logged in
      if (_auth.currentUser != null &&
          _auth.currentUser?.uid == currentUserId) {
        log('WARNING: User still logged in after reset, forcing manual signout');
        await _auth.signOut();
      }

      // Delete any remnant Firebase Auth files
      await clearSpecificAuthCacheFiles();

      // Show logout success message
      showAppMessage('Logged Out', 'You have successfully logged out.');

      // Add a short delay to ensure the UI updates and message is shown
      await Future.delayed(const Duration(milliseconds: 500));

      Get.offAll(() => const LoginPhoneScreen(), predicate: (_) => false);

      log('User logged out successfully');
    } catch (e) {
      log('Error during logout: $e');
      showAppMessage('Error', 'Failed to log out. Please try again.', isError: true);
    }
  }

  // Method to target specific Firebase Auth cache files
  Future<void> clearSpecificAuthCacheFiles() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final cacheDir = await getTemporaryDirectory();

      // List of file patterns related to Firebase Auth
      final patterns = [
        'com.google.firebase.auth',
        'FirebaseAuthBlob',
        'firebase_auth',
        'oauth_token',
        'google_sign_in',
        'frc:',
        '.token'
      ];

      // Check app directory for auth files
      if (appDir.existsSync()) {
        await _deleteMatchingFiles(appDir, patterns);
      }

      // Check temp/cache directory for auth files
      if (cacheDir.existsSync()) {
        await _deleteMatchingFiles(cacheDir, patterns);
      }

      log('Auth-specific cache files cleared');
    } catch (e) {
      log('Error clearing auth cache files: $e');
    }
  }

  // Helper method to delete files matching patterns
  Future<void> _deleteMatchingFiles(
      Directory directory, List<String> patterns) async {
    try {
      await for (final entity in directory.list(recursive: true)) {
        if (entity is File) {
          for (final pattern in patterns) {
            if (entity.path.toLowerCase().contains(pattern.toLowerCase())) {
              try {
                if (entity.existsSync()) {
                  await entity.delete();
                  log('Deleted auth cache file: ${entity.path}');
                }
              } catch (e) {
                log('Error deleting specific file: $e');
              }
              break;
            }
          }
        }
      }
    } catch (e) {
      log('Error scanning directory: $e');
    }
  }

  // New method to check if a user has a pending incomplete registration for too long
  Future<bool> checkIncompleteRegistration() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;

      // If user has no email, they're likely in the middle of registration
      if (currentUser.email == null || currentUser.email!.isEmpty) {
        log('User has no email linked, checking creation time');

        // Get user metadata
        final metadata = currentUser.metadata;
        final creationTime = metadata.creationTime;

        if (creationTime != null) {
          // Calculate how long the user has been in this state
          final now = DateTime.now();
          final difference = now.difference(creationTime);

          // If user has been in incomplete registration for more than 1 hour, consider it abandoned
          if (difference.inHours > 1) {
            log('User registration incomplete for more than 1 hour, forcing sign out');
            await _auth.signOut();
            showAppMessage('Session Expired', 'Please sign up again to complete your registration');
            return true;
          } else {
            // Check Firestore to see if they've started but not completed registration
            final userDoc =
                await _firestore.collection('users').doc(currentUser.uid).get();

            if (!userDoc.exists) {
              // They have phone auth but no Firestore document at all
              log('User authenticated but no Firestore document exists');
              return true;
            } else if (userDoc.exists) {
              final userData = userDoc.data();
              // Check if email is missing or empty in Firestore
              if (userData != null &&
                  (userData['email'] == null || userData['email'] == '')) {
                log('User has Firestore document but incomplete data');
                return true;
              }
            }
          }
        }
      }

      return false;
    } catch (e) {
      log('Error checking incomplete registration: $e');
      return false;
    }
  }

  // Combined signup flow - phone verification with callbacks
  Future<void> signUpWithPhoneCombined(
    String phonenumber,
    String phonecode, {
    required Function() onCodeSent,
    required Function(String) onError,
    required Function() onAutoVerified,
  }) async {
    log('Combined signup: Attempting to verify phone number: $phonenumber and code: $phonecode');
    try {
      // Check if user is already authenticated with phone
      final currentUser = _auth.currentUser;
      if (currentUser != null && currentUser.phoneNumber != null) {
        // Check if this is the same phone number
        final formattedPhoneNumber = phonecode + phonenumber;
        if (currentUser.phoneNumber == formattedPhoneNumber) {
          // User is already authenticated with this phone number
          // Check if they have completed registration
          final userDoc = await _firestore.collection('users').doc(currentUser.uid).get();
          if (userDoc.exists) {
            // User already exists in Firestore, notify caller without silent redirect
            onError('This phone number is already registered. Please log in instead.');
            return;
          } else {
            // User is authenticated but hasn't completed signup - let them continue
            log('User already authenticated with this phone, continuing signup...');
            this.phoneCode.value = phonecode;
            this.phoneNumber.value = phonenumber;
            onAutoVerified();
            return;
          }
        } else {
          // Different phone number - sign out first
          log('Different phone number detected, signing out previous session');
          await _auth.signOut();
        }
      }

      final problem = await phoneAccountProblem(phonecode + phonenumber,
          isSignup: true);
      if (problem != null) {
        onError(problem);
        return;
      }

      log('verifying...');
      await _auth.verifyPhoneNumber(
        phoneNumber: phonecode + phonenumber,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) async {
          log('Verification completed automatically with credential: $credential');
          try {
            // First sign in with the credential
            await _auth.signInWithCredential(credential);
            log('User signed in automatically.');

            // The login id belongs to the full number with its country code, so
            // the same number in two countries is never treated as one member.
            final userDoc = await _firestore
                .collection('users')
                .doc(_auth.currentUser!.uid)
                .get();

            // If this is an existing user trying to sign up again
            if (userDoc.exists) {
              await _auth.signOut();
              onError('This phone number is already registered. Please log in instead.');
              return;
            }

            // For new users, continue with registration
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(
                'registration_started', DateTime.now().toIso8601String());

            this.phoneCode.value = phonecode;
            this.phoneNumber.value = phonenumber;
            
            // Call success callback for auto-verification
            onAutoVerified();
          } catch (e) {
            log('Automatic sign-in failed: $e');
            onError('Automatic sign-in failed. Please try again.');
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          log('Verification Failed: ${e.code} - ${e.message}');
          onError(e.message ?? 'Phone verification failed');
        },
        codeSent: (String verificationId, int? resendToken) {
          log('Code sent. Verification ID: $verificationId');
          this.verificationId.value = verificationId;
          this.phoneCode.value = phonecode;
          this.phoneNumber.value = phonenumber;
          // Call the callback to show OTP modal
          onCodeSent();
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          log('Code auto-retrieval timeout. Verification ID: $verificationId');
          this.verificationId.value = verificationId;
          log('OTP auto-retrieval timed out');
        },
      );
    } catch (e) {
      log('Error during phone sign-up: $e');
      onError('Failed to send the code. Please try again.');
    }
  }

  // Combined flow - verify OTP with callbacks
  // This version keeps user signed in for signup flow
  Future<void> verifyOTPCombined(
    String otpCode, {
    required Function() onSuccess,
    required Function(String) onError,
  }) async {
    try {
      log('Combined flow: Verifying OTP: $otpCode');

      // Validate OTP length
      if (otpCode.length != 6) {
        onError('Please enter a valid 6-digit OTP');
        return;
      }

      // DO NOT reset Firebase Auth here - keep the existing session
      // This prevents creating multiple auth sessions during signup
      log('Setting up credentials with verification ID: ${verificationId.value}');

      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: verificationId.value,
        smsCode: otpCode,
      );

      // Sign in with the credential
      log('Attempting to sign in with credential');
      final userCredential = await _auth.signInWithCredential(credential);
      final user = userCredential.user;
      log('Sign in successful, user: ${user?.uid}');

      // Force refresh auth state to ensure UI updates properly
      await forceRefreshAuthState();

      String? uid = await getUidFromClipboard();
      if (uid != null) {
        await deferredDeepLinkHandler(uid, true);
      }

      if (user != null) {
        // Check if user exists in Firestore
        final userDoc =
            await _firestore.collection('users').doc(user.uid).get();
        log('User document exists: ${userDoc.exists}');

        if (userDoc.exists) {
          // User already exists, should not happen in signup flow
          onError('This phone number is already registered. Please login instead.');
          await _auth.signOut();
          Get.offAll(() => const LoginPhoneScreen(), predicate: (_) => false);
        } else {
          // New user, call success callback
          log('New user verified successfully');
          onSuccess();
        }
      }
    } catch (e) {
      log('OTP verification error: $e');
      onError('Invalid OTP or verification failed');
    }
  }

  // Combined login flow - phone verification with callbacks
  Future<void> loginWithPhoneCombined(
    String phonenumber,
    String phonecode, {
    required Function() onCodeSent,
    required Function(String) onError,
    required Function() onAutoVerified,
  }) async {
    log('Combined login: Attempting to verify phone number: $phonenumber and code: $phonecode');
    try {
      // Reset Firebase Auth completely
      await _resetFirebaseAuth();

      final problem = await phoneAccountProblem(phonecode + phonenumber,
          isSignup: false);
      if (problem != null) {
        onError(problem);
        return;
      }

      log('verifying...');
      await _auth.verifyPhoneNumber(
        phoneNumber: phonecode + phonenumber,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) async {
          log('Verification completed automatically with credential: $credential');
          try {
            // First sign in with the credential
            await _auth.signInWithCredential(credential);
            log('User signed in automatically.');

            // Even with automatic verification, ensure user exists in database
            final user = _auth.currentUser;
            if (user != null) {
              final userDoc =
                  await _firestore.collection('users').doc(user.uid).get();

              if (userDoc.exists) {
                // Get Firebase auth token, print it and save to shared preferences
                final authToken = await user.getIdToken();
    

                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('authToken', authToken ?? '');
                log('Auth token saved to shared preferences');

                // User exists, go to home screen
                showAppMessage('Success', 'Logged in successfully');

                // Force refresh the profile controller to load the correct user data
                final profileController = Get.find<ProfileController>();
                await profileController.fetchUser();

                // Process any deferred deep links after successful login
                try {
                  final deepLinkingService = Get.find<DeepLinkingService>();
                  await deepLinkingService.processDeferredLinks();
                } catch (e) {
                  log('Error processing deferred links after login: $e');
                }

                // Call success callback for auto-verification
                onAutoVerified();
              } else {
                // User authenticated but no Firestore record exists
                onError('Account information missing. Please sign up first.');
                await _auth.signOut();
                Get.offAll(() => const CombinedSignUpScreen());
              }
            }
          } catch (e) {
            log('Automatic sign-in failed: $e');
            onError('Automatic sign-in failed. Please try again.');
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          log('Verification Failed: ${e.code} - ${e.message}');
          onError(e.message ?? 'Phone verification failed');
        },
        codeSent: (String verificationId, int? resendToken) {
          log('Code sent. Verification ID: $verificationId');
          this.verificationId.value = verificationId;
          this.phoneCode.value = phonecode;
          this.phoneNumber.value = phonenumber;
          // Call the callback to show OTP modal
          onCodeSent();
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          log('Code auto-retrieval timeout. Verification ID: $verificationId');
          this.verificationId.value = verificationId;
          log('OTP auto-retrieval timed out');
        },
      );
    } catch (e) {
      log('Error during phone login: $e');
      onError('Failed to send the code. Please try again.');
    }
  }

  // Combined flow - verify OTP for login with callbacks
  Future<void> verifyLoginOTPCombined(
    String otpCode, {
    required Function() onSuccess,
    required Function(String) onError,
  }) async {
    try {
      log('Combined login flow: Verifying OTP: $otpCode');

      // Validate OTP length
      if (otpCode.length != 6) {
        onError('Please enter a valid 6-digit OTP');
        return;
      }

      // Perform a full reset of Firebase Auth
      await _resetFirebaseAuth();

      log('Setting up credentials with verification ID: ${verificationId.value}');

      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: verificationId.value,
        smsCode: otpCode,
      );

      // Sign in with the credential
      log('Attempting to sign in with credential');
      final userCredential = await _auth.signInWithCredential(credential);
      final user = userCredential.user;
      log('Sign in successful, user: ${user?.uid}');

      // Force refresh auth state to ensure UI updates properly
      await forceRefreshAuthState();

      String? uid = await getUidFromClipboard();
      if (uid != null) {
        await deferredDeepLinkHandler(uid, true);
      }

      if (user != null) {
        // Check if user exists in Firestore
        final userDoc =
            await _firestore.collection('users').doc(user.uid).get();
        log('User document exists: ${userDoc.exists}');

        if (userDoc.exists) {
          // Get Firebase auth token and save to shared preferences
          final authToken = await user.getIdToken();

          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('authToken', authToken ?? '');
          log('Auth token saved to shared preferences');

          // User exists, go to home screen
          showAppMessage('Success', 'Logged in successfully');

          // Force refresh the profile controller to load the correct user data
          final profileController = Get.find<ProfileController>();
          await profileController.fetchUser();

          // Process any deferred deep links after successful login
          try {
            final deepLinkingService = Get.find<DeepLinkingService>();
            await deepLinkingService.processDeferredLinks();
          } catch (e) {
            log('Error processing deferred links after login: $e');
          }

          // Call success callback
          onSuccess();
        } else {
          // User doesn't exist in database yet
          onError('Account not found. Please sign up first.');
          await _auth.signOut();
          Get.offAll(() => const CombinedSignUpScreen(), predicate: (_) => false);
        }
      }
    } catch (e) {
      log('OTP verification error: $e');
      onError('Invalid OTP or verification failed');
    }
  }
}
