import 'dart:developer';

import 'package:firebase_auth/firebase_auth.dart';

/// True when the login account has the admin role, which only the server can give.
Future<bool> hasAdminRole(User user) async {
  try {
    final token =
        await user.getIdTokenResult().timeout(const Duration(seconds: 10));
    return token.claims?['admin'] == true;
  } catch (e) {
    log('Admin role check failed: $e');
    return false;
  }
}
