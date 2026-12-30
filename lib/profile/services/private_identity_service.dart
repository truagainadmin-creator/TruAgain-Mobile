import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Reads and saves the SSN in its own record. Other members can read the main
/// profile, so the SSN must never be saved there.
class PrivateIdentityService {
  static DocumentReference<Map<String, dynamic>> _identityDoc(String uid) =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('private')
          .doc('identity');

  /// Returns the saved SSN, or null when it is missing or may not be read.
  static Future<String?> loadSSN(String uid) async {
    try {
      final snapshot = await _identityDoc(uid).get();
      return snapshot.data()?['SSN'] as String?;
    } catch (e) {
      log('Private details could not be loaded: $e');
      return null;
    }
  }

  static Future<void> saveSSN(String uid, String ssn) =>
      _identityDoc(uid).set({'SSN': ssn}, SetOptions(merge: true));
}
