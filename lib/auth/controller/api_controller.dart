import 'dart:convert';
import 'dart:developer';
import 'package:truagain/common/app_message.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../dean_office/model/credit_report_model.dart';

class APIController extends GetxController {
  static const String baseUrl = 'https://us-central1-truagain-54d2b.cloudfunctions.net/api';

  Future<String?> getAuthToken() async {
    try {
      // Try to get token from Firebase Auth current user first
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        return await user.getIdToken();
      }

      // Fallback to SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('authToken');
    } catch (e) {
      log('Error getting auth token: $e');
      return null;
    }
  }

  Future<CreditReportResponse?> getReportIssues(String text) async {
    try {
      // Get authentication token
      final token = await getAuthToken();

      if (token == null || token.isEmpty) {
        showAppMessage('Error', 'Authentication required. Please login again.', isError: true);
        return null;
      }

      // Prepare request data
      final requestData = {
        'text': text,
      };

      // Prepare headers
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

      // Build the URL
      final url = Uri.parse('$baseUrl/get-credit-issues');

      log('API Request: POST ${url.toString()}');

      // Make the API call
      final response = await http.post(
        url,
        headers: headers,
        body: jsonEncode(requestData),
      );

      log('API Response: ${response.statusCode} ${response.reasonPhrase}');

      if (response.statusCode == 200) {
        log('Credit issues retrieved successfully');
        final responseData = jsonDecode(response.body) as Map<String, dynamic>;

        // Parse response using the model
        final creditReport = CreditReportResponse.fromJson(responseData);

        return creditReport;
      } else {
        log('Failed to get credit issues: ${response.statusCode}');
        _handleHttpError(response.statusCode, response.body);
        return null;
      }
    } catch (e) {
      log('Error in getReportIssues: $e');

      if (e.toString().contains('timeout')) {
        showAppMessage('Error', 'Request timeout. Please try again.', isError: true);
      } else if (e.toString().contains('SocketException')) {
        showAppMessage('Error', 'Network error. Please check your connection.', isError: true);
      } else {
        showAppMessage('Error', 'An unexpected error occurred', isError: true);
      }

      return null;
    }
  }

  /// The reason the server gave for refusing a request, if it sent one.
  String? _serverMessage(String responseBody) {
    try {
      final message = (jsonDecode(responseBody) as Map<String, dynamic>)['error'];
      return message is String && message.isNotEmpty ? message : null;
    } catch (_) {
      return null;
    }
  }

  void _handleHttpError(int statusCode, String responseBody) {
    switch (statusCode) {
      case 401:
        showAppMessage('Error', 'Authentication failed. Please login again.', isError: true);
        break;
      case 400:
        showAppMessage('Error', _serverMessage(responseBody) ?? 'Invalid request. Please check your input.', isError: true);
        break;
      case 500:
        showAppMessage('Error', 'Server error. Please try again later.', isError: true);
        break;
      case 404:
        showAppMessage('Error', 'Service not found. Please try again later.', isError: true);
        break;
      default:
        showAppMessage('Error', 'Request failed with status: $statusCode', isError: true);
        break;
    }
  }

  // Get credit report JSON from SharedPreferences
  static Future<String?> getCreditReportFromSharedPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('credit_report_json');
    } catch (e) {
      log('Error retrieving credit report from SharedPreferences: $e');
      return null;
    }
  }

  // Clear credit report JSON from SharedPreferences
  static Future<void> clearCreditReportFromSharedPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('credit_report_json');
      log('Credit report JSON cleared from SharedPreferences');
    } catch (e) {
      log('Error clearing credit report from SharedPreferences: $e');
    }
  }

  // Generate dispute letter using the new API
  Future<String?> generateDisputeLetter({
    required List<Map<String, dynamic>> accounts,
    required Map<String, dynamic> user,
    int round = 1,
    bool isFinal = false,
  }) async {
    try {
      // Get authentication token
      final token = await getAuthToken();

      if (token == null || token.isEmpty) {
        showAppMessage('Error', 'Authentication required. Please login again.', isError: true);
        return null;
      }

      // Prepare request data matching the expected format
      final requestData = {
        'accounts': accounts,
        'user': user,
        'round': round,
        'final': isFinal,
      };

      // Prepare headers
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

      // Build the URL
      final url = Uri.parse('$baseUrl/generate-credit-report');

      log('API Request: POST ${url.toString()}');

      // Make the API call
      final response = await http.post(
        url,
        headers: headers,
        body: jsonEncode(requestData),
      );

      log('API Response: ${response.statusCode} ${response.reasonPhrase}');

      if (response.statusCode == 201) {
        log('Dispute letter generated successfully');
        final responseData = jsonDecode(response.body) as Map<String, dynamic>;
        return responseData['response'] as String?;
      } else {
        log('Failed to generate dispute letter: ${response.statusCode}');
        _handleHttpError(response.statusCode, response.body);
        return null;
      }
    } catch (e) {
      log('Error in generateDisputeLetter: $e');

      if (e.toString().contains('timeout')) {
        showAppMessage('Error', 'Request timeout. Please try again.', isError: true);
      } else if (e.toString().contains('SocketException')) {
        showAppMessage('Error', 'Network error. Please check your connection.', isError: true);
      } else {
        showAppMessage('Error', 'An unexpected error occurred', isError: true);
      }

      return null;
    }
  }
}
