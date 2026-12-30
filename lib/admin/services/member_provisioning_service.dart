import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:truagain/auth/model/subscription_type.dart';
import 'package:truagain/constants/environment.dart';

/// Creates members through the server, which makes the login and the member
/// record together. This is the same route the website uses.
class MemberProvisioningService {
  /// Creates one member. Throws an [Exception] with a readable message.
  static Future<void> createMember({
    required String email,
    required String phone,
    required SubscriptionType plan,
  }) async {
    final planId = await _findPlanId(plan);
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw Exception('Please sign in again.');

    final response = await http
        .post(
          Uri.parse('${Environment.apiBaseUrl}/admin-create-subscription'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'user': {
              'email': email,
              'phone': phone,
              'plan': plan == SubscriptionType.years ? 'annual' : 'monthly',
              'planId': planId,
            },
          }),
        )
        .timeout(const Duration(seconds: 60));

    if (response.statusCode != 200) {
      throw Exception(_readError(response.body));
    }
  }

  static Future<String> _findPlanId(SubscriptionType plan) async {
    final snapshot = await FirebaseFirestore.instance.collection('plans').get();
    for (final doc in snapshot.docs) {
      final interval = doc.data()['interval'] as Map<String, dynamic>? ?? {};
      final planType = SubscriptionType.fromPlanInterval(
        units: (interval['units'] ?? '').toString(),
        length: (interval['length'] as num?)?.toInt() ?? 1,
      );
      if (planType == plan) return doc.id;
    }
    throw Exception('This plan is not set up yet.');
  }

  static String _readError(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] != null) {
        return decoded['error'].toString();
      }
    } on FormatException {
      // The server did not send a readable answer.
    }
    return 'The server could not create this member.';
  }
}
