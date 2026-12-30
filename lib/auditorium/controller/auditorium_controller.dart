import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';

import '../../auth/model/User_model.dart';
import '../model/book_model.dart';
import '../model/course_model.dart';

class AuditoriumController extends GetxController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  var userModel = Rxn<UserModel>();

  // To indicate loading state
  var isLoading = false.obs;
  var otpVerified = false.obs;

  @override
  void onInit() {
    super.onInit();
    fetchUser();
  }

  /// Fetch current user data from Firestore and set isEmailVerified
  Future<void> fetchUser() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      isLoading.value = true;
      DocumentSnapshot userDoc =
          await _firestore.collection('users').doc(uid).get();

      if (userDoc.exists) {
        Map<String, dynamic> data = userDoc.data() as Map<String, dynamic>;
        userModel.value = UserModel.fromMap(data, documentId: userDoc.id);
      }
    } catch (e) {
      log(e.toString());
    } finally {
      isLoading.value = false;
    }
  }

  Stream<List<Book>> getBooksStream() {
    return FirebaseFirestore.instance
        .collection('books')
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => Book.fromDocument(doc)).toList());
  }

  Stream<List<CourseModel>> getCourses() {
    return _firestore.collection('courses').snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return CourseModel.fromFirestore(doc.data(), doc.id);
      }).toList();
    });
  }
}
