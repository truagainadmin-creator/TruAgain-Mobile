import 'dart:convert';
import 'dart:developer';

import 'package:http/http.dart' as http;
import 'package:truagain/constants/environment.dart';

/// Asks the server if a phone number already has a TruAgain account, before any
/// SMS is sent. Returns the message to show when no code should be sent, or null
/// to go on. If the check itself fails the code is still sent, because the
/// account is checked again after the code is entered.
Future<String?> phoneAccountProblem(String phone, {required bool isSignup}) async {
  try {
    final response = await http
        .post(
          Uri.parse('${Environment.apiBaseUrl}/phone-has-account'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'phone': phone}),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode == 429) {
      return 'Too many tries. Please wait 10 minutes and try again.';
    }
    if (response.statusCode != 200) return null;
    final bool hasAccount = jsonDecode(response.body)['hasAccount'] == true;
    if (hasAccount && isSignup) {
      return 'This phone number is already registered. Please log in instead.';
    }
    if (!hasAccount && !isSignup) {
      return 'No account found with this number. Check the number or sign up first.';
    }
  } catch (e) {
    log('Phone check failed: $e');
  }
  return null;
}
