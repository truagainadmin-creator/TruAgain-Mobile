import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'package:flutter/foundation.dart';
import 'package:truagain/common/app_message.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../dean_office/model/credit_report_model.dart';

class APIController extends GetxController {
  static const String baseUrl = 'https://us-central1-truagain-54d2b.cloudfunctions.net/api';
  static const Duration _requestTimeout = Duration(seconds: 60);

  String? lastErrorMessage;

  Future<String?> getAuthToken({bool forceRefresh = false}) async {
    try {
      // Try to get token from Firebase Auth current user first
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        return await user.getIdToken(forceRefresh);
      }

      // Fallback to SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('authToken');
    } catch (e) {
      debugPrint('APIController: Error getting auth token: $e');
      log('Error getting auth token: $e');
      return null;
    }
  }

  void _recordError(String message, {bool showSnackbar = true}) {
    lastErrorMessage = message;
    if (showSnackbar) {
      showAppMessage('Error', message, isError: true);
    }
  }

  String _formatExceptionError(Object e) {
    if (e is TimeoutException || e.toString().toLowerCase().contains('timeout')) {
      return 'Request timed out. Please try again.';
    }
    if (e.toString().contains('SocketException')) {
      return 'Network error. Please check your internet connection.';
    }
    return 'Request error: $e';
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
      final decoded = jsonDecode(responseBody) as Map<String, dynamic>;
      final message = decoded['error'] ?? decoded['message'];
      final details = decoded['details'];
      if (message is String && message.isNotEmpty) {
        if (details is String && details.isNotEmpty && details != message) {
          return '$message ($details)';
        }
        return message;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  void _handleHttpError(
    int statusCode,
    String responseBody, {
    bool showSnackbar = true,
  }) {
    final serverMsg = _serverMessage(responseBody);
    debugPrint('APIController HTTP $statusCode: $responseBody');
    String message;
    switch (statusCode) {
      case 401:
        message = serverMsg ?? 'Authentication failed. Please login again.';
        break;
      case 403:
        message = serverMsg ?? 'Session expired or unauthorized. Please login again.';
        break;
      case 400:
        message = serverMsg ?? 'Invalid request. Please check your input.';
        break;
      case 500:
        message = serverMsg != null
            ? 'Server error (500): $serverMsg'
            : 'Server error (500). Please try again later.';
        break;
      case 404:
        message = 'Service endpoint not found (404).';
        break;
      default:
        message = serverMsg != null
            ? 'Request failed ($statusCode): $serverMsg'
            : 'Request failed with status: $statusCode';
        break;
    }
    _recordError(message, showSnackbar: showSnackbar);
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
    bool showErrorSnackbar = true,
  }) async {
    lastErrorMessage = null;
    try {
      // Get authentication token
      var token = await getAuthToken();

      if (token == null || token.isEmpty) {
        _recordError(
          'Authentication required. Please login again.',
          showSnackbar: showErrorSnackbar,
        );
        return null;
      }

      // Prepare request data matching the expected format
      final requestData = {
        'accounts': accounts,
        'user': user,
        'round': round,
        'final': isFinal,
      };

      // Build the URL
      final url = Uri.parse('$baseUrl/generate-credit-report');
      debugPrint('API Request: POST $url (accounts=${accounts.length}, round=$round, final=$isFinal)');
      log('API Request: POST ${url.toString()}');

      Future<http.Response> sendPost(String authToken) {
        return http
            .post(
              url,
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $authToken',
              },
              body: jsonEncode(requestData),
            )
            .timeout(_requestTimeout);
      }

      var response = await sendPost(token);

      // Refresh token once if the backend rejects a stale Firebase ID token.
      if ((response.statusCode == 401 || response.statusCode == 403) &&
          FirebaseAuth.instance.currentUser != null) {
        final refreshedToken = await getAuthToken(forceRefresh: true);
        if (refreshedToken != null && refreshedToken.isNotEmpty) {
          response = await sendPost(refreshedToken);
        }
      }

      debugPrint('API Response: ${response.statusCode} ${response.reasonPhrase}');
      log('API Response: ${response.statusCode} ${response.reasonPhrase}');

      if (response.statusCode == 201 || response.statusCode == 200) {
        log('Dispute letter generated successfully');
        final responseData = jsonDecode(response.body) as Map<String, dynamic>;
        final letter = responseData['response'] as String?;
        if (letter == null || letter.trim().isEmpty) {
          _recordError(
            'The server returned an empty dispute letter.',
            showSnackbar: showErrorSnackbar,
          );
          return null;
        }
        return letter;
      } else {
        log('Failed to generate dispute letter: ${response.statusCode}');
        _handleHttpError(
          response.statusCode,
          response.body,
          showSnackbar: showErrorSnackbar,
        );
        return null;
      }
    } catch (e) {
      debugPrint('Error in generateDisputeLetter: $e');
      log('Error in generateDisputeLetter: $e');
      _recordError(
        _formatExceptionError(e),
        showSnackbar: showErrorSnackbar,
      );
      return null;
    }
  }
}
