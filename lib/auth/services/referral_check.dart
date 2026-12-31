import 'dart:convert';
import 'dart:developer';

import 'package:http/http.dart' as http;
import 'package:truagain/constants/environment.dart';

/// Asks the server which member a referral code belongs to. Returns that
/// member's id, or null when the code is not valid. Sign-up goes on either way.
Future<String?> findReferrerId(String code) async {
  try {
    final response = await http
        .post(
          Uri.parse('${Environment.apiBaseUrl}/check-referral'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'code': code}),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return null;
    return jsonDecode(response.body)['referrerId'] as String?;
  } catch (e) {
    log('Referral check failed: $e');
    return null;
  }
}
