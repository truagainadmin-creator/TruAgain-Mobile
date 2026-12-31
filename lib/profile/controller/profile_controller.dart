// lib/profile/controller/profile_controller.dart

import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'package:truagain/common/app_message.dart';
import 'package:truagain/constants/environment.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as path;
import 'package:http/http.dart' as http;

import '../../auth/model/User_model.dart';
import '../services/private_identity_service.dart';

class ProfileController extends GetxController {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // Observable user model
  var userModel = Rxn<UserModel>();

  // To indicate loading state
  var isLoading = false.obs;
  var otpVerified = false.obs;

  StreamSubscription<User?>? _authSubscription;

  // This controller stays in memory after logout, so the last member's profile
  // is cleared here and the next member's profile is loaded on every login.
  @override
  void onInit() {
    super.onInit();
    _authSubscription = _auth.authStateChanges().listen((user) {
      if (userModel.value?.id != user?.uid) userModel.value = null;
      if (user != null) fetchUser();
    });
  }

  @override
  void onClose() {
    _authSubscription?.cancel();
    super.onClose();
  }

  /// Fetch current user data from Firestore and set isEmailVerified
  Future<void> fetchUser() async {
    try {
      User? currentUser = _auth.currentUser;
      if (currentUser == null) return;

      isLoading.value = true;
      String uid = currentUser.uid;

      // Get user document from Firestore
      DocumentSnapshot userDoc =
          await _firestore.collection('users').doc(uid).get();

      if (userDoc.exists) {
        Map<String, dynamic> data = userDoc.data() as Map<String, dynamic>;

        // Create new UserModel with fresh data
        final profile = UserModel.fromMap(data, documentId: userDoc.id);
        final savedSSN = await PrivateIdentityService.loadSSN(uid);
        if (savedSSN != null) profile.SSN = savedSSN;
        // The member may have logged out while this was loading
        if (_auth.currentUser?.uid != uid) return;
        userModel.value = profile;

        // Force update observers
        userModel.refresh();

        log('User profile loaded successfully: ${userModel.value?.email}');
      } else {
        log('User document does not exist in Firestore for UID: $uid');
        userModel.value = null;
      }
    } catch (e) {
      log('Error fetching user data: $e');
      userModel.value = null;
    } finally {
      isLoading.value = false;
    }
  }

  /// Update content filter level preference
  Future<void> updateContentFilterLevel(String level) async {
    try {
      isLoading.value = true;
      String uid = _auth.currentUser!.uid;

      // Update in Firestore
      await _firestore.collection('users').doc(uid).update({
        'contentFilterLevel': level,
      });

      // Update local model
      userModel.update((user) {
        if (user != null) {
          user.contentFilterLevel = level;
        }
      });

      showAppMessage('Success', 'Content filter settings updated.');
    } catch (e) {
      showAppMessage('Error', 'Failed to update content filter settings. Please try again.', isError: true);
      log('Error updating content filter: $e');
    } finally {
      isLoading.value = false;
    }
  }

  /// Get blocked users
  Future<List<String>> getBlockedUsers() async {
    try {
      isLoading.value = true;
      String uid = _auth.currentUser!.uid;

      DocumentSnapshot userDoc =
          await _firestore.collection('users').doc(uid).get();
      if (userDoc.exists) {
        Map<String, dynamic> data = userDoc.data() as Map<String, dynamic>;
        return List<String>.from(data['blockedUsers'] ?? []);
      }
      return [];
    } catch (e) {
      log('Error fetching blocked users: $e');
      return [];
    } finally {
      isLoading.value = false;
    }
  }

  /// Re-authenticate the user
  Future<bool> reAuthenticate(String currentPassword) async {
    try {
      isLoading.value = true;
      User? user = _auth.currentUser;
      if (user == null) return false;

      AuthCredential credential = EmailAuthProvider.credential(
          email: user.email!, password: currentPassword);
      user.reload();

      await user.reauthenticateWithCredential(credential);
      return true;
    } catch (e) {
      showAppMessage('Error', 'We could not confirm it is you. Check your details and try again.', isError: true);
      log(e.toString());
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Upload image to Firebase Storage and update userAvatar in Firestore
  Future<String?> uploadImage(File file) async {
    try {
      isLoading.value = true;
      String uid = _auth.currentUser!.uid;
      String fileName = path.basename(file.path);
      Reference storageRef =
          _storage.ref().child('user_avatars').child(uid).child(fileName);

      // Android sends no file type by itself, and the storage rules check it.
      final extension = path.extension(fileName).toLowerCase().replaceFirst('.', '');
      final imageType = extension.isEmpty || extension == 'jpg' ? 'jpeg' : extension;
      UploadTask uploadTask = storageRef.putFile(
          file, SettableMetadata(contentType: 'image/$imageType'));
      TaskSnapshot snapshot = await uploadTask;

      String downloadURL = await snapshot.ref.getDownloadURL();

      // Update user document with new avatar URL
      await _firestore.collection('users').doc(uid).update({
        'userAvatar': downloadURL,
      });

      // Update local user model
      userModel.update((user) {
        user?.userAvatar = downloadURL;
      });

      // **Update all posts where userId matches the current user's ID in batches**
      QuerySnapshot postsSnapshot = await _firestore
          .collection('posts')
          .where('userId', isEqualTo: uid)
          .get();

      if (postsSnapshot.docs.isNotEmpty) {
        final batch = _firestore.batch();
        for (final postDoc in postsSnapshot.docs) {
          batch.update(postDoc.reference, {'userAvatar': downloadURL});
        }
        await batch.commit();
      }

      // Optionally, notify the UI about the successful upload
      return downloadURL;
    } catch (e) {
      showAppMessage('Error', 'Failed to upload image.', isError: true);
      log(e.toString());
      return null;
    } finally {
      isLoading.value = false;
    }
  }

  /// Send password reset email to the user
  Future<void> sendPasswordResetEmail() async {
    try {
      isLoading.value = true;
      String email = _auth.currentUser!.email!;
      await _auth.sendPasswordResetEmail(email: email);
      // Consider handling success in the UI layer
    } catch (e) {
      showAppMessage('Error', 'Failed to send password reset email.', isError: true);
      log(e.toString());
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> sendVerificationAndMonitor(String email) async {
    try {
      // Check if the email is being changed
      bool isEmailChanged = email != _auth.currentUser!.email;

      if (isEmailChanged) {
        // Send the email verification link
        await _auth.currentUser!.verifyBeforeUpdateEmail(email);

        showAppMessage('Email Verification', 'A verification link has been sent to your new email address. Please verify it.');

        // Wait for email verification (bounded to 5 minutes)
        bool isEmailVerified = false;
        const int maxAttempts = 60;

        for (int attempt = 0; attempt < maxAttempts; attempt++) {
          await Future.delayed(const Duration(seconds: 5));
          final current = _auth.currentUser;
          if (current == null) return false;
          await current.reload();
          isEmailVerified = _auth.currentUser?.emailVerified ?? false;
          if (isEmailVerified) break;
        }

        if (isEmailVerified) {
          return true;
        } else {
          showAppMessage('Error', 'Email verification failed. Please try again.', isError: true);
          return false;
        }
      } else {
        // If the email is not changed, no need to verify
        return true;
      }
    } catch (e) {
      showAppMessage('Error', 'Failed to send verification. Please try again.', isError: true);
      log(e.toString());
      return false;
    }
  }

  Future<void> updateProfileAfterVerification({
    required String fullName,
    String? password,
    required String SSN,
    required String address,
    required String city,
    required String state,
    required String zipCode,
    required String dateOfBirth,
    required String gender,
    File? profileImage,
  }) async {
    _auth.currentUser!.reload();

    try {
      isLoading.value = true;
      String uid = _auth.currentUser!.uid;

      if (profileImage != null) {
        await uploadImage(profileImage);
      }

      Map<String, dynamic> updateData = {
        'name': fullName,
        'address': address,
        'City': city,
        'state': state,
        'ZIPCode': zipCode,
        'dateOfBirth': dateOfBirth,
        'gender': gender,
      };

      if (password != null && password.isNotEmpty) {
        await _auth.currentUser!.updatePassword(password);
      }

      if (SSN != userModel.value?.SSN) {
        await PrivateIdentityService.saveSSN(uid, SSN);
      }
      await _firestore.collection('users').doc(uid).update(updateData);

      await fetchUser();
      showAppMessage('Success', 'Profile updated successfully.');
    } catch (e) {
      showAppMessage('Error', 'Failed to update profile. Please try again.', isError: true);
      log(e.toString());
    } finally {
      isLoading.value = false;
    }
  }

  /// Function to verify the phone number
  Future<void> verifyPhoneNumber(
      String phoneNumber,
      Function(String) verificationCompleted,
      Function(String) verificationFailed,
      Function(String) codeSent,
      Function(String) codeAutoRetrievalTimeout) async {
    try {
      isLoading.value = true;
      await _auth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        timeout: const Duration(minutes: 1),
        verificationCompleted: (PhoneAuthCredential credential) async {
          try {
            await _auth.currentUser!.updatePhoneNumber(credential);
            verificationCompleted("Phone number updated successfully");
          } catch (e) {
            log("Failed to update phone number: $e");
            verificationFailed(
                "Failed to update phone number. Please try again.");
          } finally {
            isLoading.value = false;
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          isLoading.value = false;
          log("Failed to verify phone number: ${e.message}");
          verificationFailed(
              "Failed to verify phone number. Check it and try again.");
        },
        codeSent: (String verificationId, int? resendToken) {
          isLoading.value = false;
          codeSent(verificationId);
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          isLoading.value = false;
          codeAutoRetrievalTimeout(verificationId);
        },
      );
    } catch (e) {
      isLoading.value = false;
      log("Failed to verify phone number: $e");
      verificationFailed("Failed to verify phone number. Please try again.");
    }
  }

  /// Update phone number with verification code
  Future<Map<String, dynamic>> updatePhoneNumber(
      String verificationId, String smsCode) async {
    try {
      isLoading.value = true;
      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      User? user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await user.updatePhoneNumber(credential);
        // Optionally, you might want to update the phone number in your database as well
        return {
          'success': true,
          'message': 'Phone number verified successfully!'
        };
      }
      return {'success': false, 'message': 'User not found. Please try again.'};
    } catch (e) {
      log('Error updating phone number: $e');
      String errorMessage = 'Failed to verify OTP. Please try again.';

      if (e.toString().contains('session-expired') ||
          e.toString().contains('expired')) {
        errorMessage = 'The SMS code has expired. Please request a new code.';
      } else if (e.toString().contains('invalid-verification-code')) {
        errorMessage = 'Invalid OTP code. Please check and try again.';
      } else if (e.toString().contains('too-many-requests')) {
        errorMessage = 'Too many attempts. Please wait before trying again.';
      }

      return {'success': false, 'message': errorMessage};
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> updateSubscriptionStatusInFirestore(String userId) async {
    try {
      // Reference to the user's document in Firestore
      final userDoc =
          FirebaseFirestore.instance.collection('users').doc(userId);

      // Update the required fields
      await userDoc.update({
        'isSubscribed': false,
        'isSubscribedWithCourses': false,
        'subscriptionStatus': 'Inactive',
      });

      log("Subscription status updated successfully for user: $userId");
      // showAppMessage("Oops",
      //     "Your Subscription has ended, Your Session has expired you need to login again!");
      // _auth.signOut();
    } catch (error) {
      log("Failed to update subscription status in Firestore: $error");
    }
  }

  Future<String> getSubscriptionStatus() async {
    if (FirebaseAuth.instance.currentUser?.email == "aneeqa178@gmail.com") {
      log("Admin is logged in, skipping subscription status check");
      return "Active";
    }
    // Check if subscriptionId is empty or null
    if (userModel.value == null || userModel.value!.subscriptionId.isEmpty) {
      log('Subscription ID is empty or null, skipping API call');
      return "NoSubscription";
    }

    final url = Uri.parse('https://api.authorize.net/xml/v1/request.api');
    final headers = {'Content-Type': 'application/json'};
    final body = {
      "ARBGetSubscriptionStatusRequest": {
        "merchantAuthentication": {
          "name": "4mNjzz97BQu",
          "transactionKey": "87u8gg4Kj8wZ4W6E",
        },
        "refId": "201100135772",
        "subscriptionId": userModel.value!.subscriptionId,
      }
    };

    try {
      final response =
          await http.post(url, headers: headers, body: json.encode(body));

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        if (responseData['messages']['resultCode'] == 'Ok') {
          final status = responseData['status'];

          log("Subscription Status: $responseData");
          if (status.toString().toLowerCase() == 'canceled' ||
              status.toString().toLowerCase() == 'inactive' ||
              status.toString().toLowerCase() != 'active') {
            await updateSubscriptionStatusInFirestore(userModel.value!.id);
          }
          return status;
        } else {
          log("Error fetching subscription status: ${responseData['messages']['message'][0]['text']}");
          return "Error";
        }
      } else {
        log("HTTP error: ${response.statusCode}, ${response.body}");
        return "Error";
      }
    } catch (error) {
      log("Error in getSubscriptionStatus: $error");
      return "Error";
    }
  }

  /// Deletes the account through the server, which first stops the
  /// subscription and then removes the login and all saved records.
  Future<void> deleteAccount() async {
    try {
      isLoading.value = true;
      final User? user = _auth.currentUser;
      if (user == null) throw Exception('User not authenticated');

      final response = await http
          .post(
            Uri.parse('${Environment.apiBaseUrl}/delete-user'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${await user.getIdToken()}',
            },
            body: jsonEncode({'userId': user.uid}),
          )
          .timeout(const Duration(seconds: 60));

      if (response.statusCode != 200) {
        throw Exception('Server answered ${response.statusCode}');
      }
      log('Account successfully deleted');
    } catch (e) {
      log('Error deleting account: $e');
      throw Exception('Failed to delete account: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadUserProfile() async {
    try {
      isLoading.value = true;

      // Force reload the current user to ensure we have the latest data
      try {
        final currentUser = _auth.currentUser;
        if (currentUser != null) {
          await currentUser.reload();
        }
      } catch (e) {
        log('Error reloading user: $e');
      }

      User? user = _auth.currentUser;
      if (user != null) {
        DocumentSnapshot userDoc =
            await _firestore.collection('users').doc(user.uid).get();
        // Rest of the method...
      }
    } catch (e) {
      // Error handling...
    } finally {
      isLoading.value = false;
    }
  }

  /// Cancel user subscription
  Future<Map<String, dynamic>> cancelSubscription() async {
    try {
      isLoading.value = true;
      
      String? userId = _auth.currentUser?.uid;
      if (userId == null) {
        return {'success': false, 'message': 'User not authenticated'};
      }

      // Get the auth token
      String? authToken = await _auth.currentUser?.getIdToken();
      if (authToken == null) {
        return {'success': false, 'message': 'Failed to get authentication token'};
      }

      final url = Uri.parse('https://us-central1-truagain-54d2b.cloudfunctions.net/api/cancel-subscription');
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $authToken',
      };
      final body = jsonEncode({
        "userId": userId,
      });

      final response = await http.post(url, headers: headers, body: body);
      
      if (response.statusCode == 200) {
        // Update local user model and Firestore
        await updateSubscriptionStatusInFirestore(userId);
        await fetchUser(); // Refresh user data
        
        showAppMessage('Success', 'Subscription cancelled successfully');
        return {'success': true, 'message': 'Subscription cancelled successfully'};
      } else {
        final errorData = jsonDecode(response.body);
        String errorMessage = errorData['error'] ?? 'Failed to cancel subscription';
        
        showAppMessage('Error', errorMessage, isError: true);
        return {'success': false, 'message': errorMessage};
      }
    } catch (e) {
      log('Error cancelling subscription: $e');
      showAppMessage('Error', 'Failed to cancel subscription. Please try again.', isError: true);
      return {'success': false, 'message': 'Failed to cancel subscription'};
    } finally {
      isLoading.value = false;
    }
  }
}
