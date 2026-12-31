import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:http/http.dart' as http;
import '../../constants/environment.dart';
import 'local_storage_controller.dart';
import '../model/message_model.dart';

String BASE_URL = Environment.openAiBaseUrl;
String API_KEY = Environment.openAiApiKey;

class _WizardApiException implements Exception {
  final String message;
  const _WizardApiException(this.message);

  @override
  String toString() => message;
}

class ChatController extends GetxController {
  final messages = RxList<Message>();
  final previousChat = RxList<String>();
  final LocalStorageController localStorageController =
      LocalStorageController();
  final RxString selectedChat = ''.obs;

  RxBool updateUserLoading = false.obs;
  RxBool isMessagesEmpty = false.obs;

  RxBool isLoadingChatResponse = false.obs;

  StreamSubscription<User?>? _authSubscription;

  // This controller can stay in memory after logout, so the next member must
  // not see these chats.
  @override
  void onInit() {
    super.onInit();
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) return;
      messages.clear();
      previousChat.clear();
      selectedChat.value = '';
    });
  }

  @override
  void onClose() {
    _authSubscription?.cancel();
    super.onClose();
  }

  Future<void> savePersistentLoadingState(String key, bool isLoading) async {
    await localStorageController.saveLoading(key, isLoading);
  }

  Future<bool> getPersistentLoadingState(String key) async {
    return await localStorageController.getLoading(key);
  }

  Future<void> addMessage(String key, Message? message) async {
    await localStorageController.saveChat(key, message);
  }

  Future<void> getChat(String key) async {
    messages.value = await localStorageController.getChat(key);
  }

  void getPreviousChat() async {
    previousChat.value = localStorageController.getChatKeys();
  }

  String createNewChatId() =>
      'chat_${DateTime.now().millisecondsSinceEpoch}';

  CollectionReference<Map<String, dynamic>>? _wizardChatsCollection() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('wizardChats');
  }

  int _parseTimestampMs(dynamic raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is Timestamp) return raw.millisecondsSinceEpoch;
    if (raw is String) {
      return int.tryParse(raw) ??
          (DateTime.tryParse(raw)?.millisecondsSinceEpoch ?? 0);
    }
    return 0;
  }

  Future<String?> uploadWizardImage(File imageFile) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return null;
    try {
      final ref = FirebaseStorage.instance.ref().child(
            'users/$uid/wizard-images/${DateTime.now().millisecondsSinceEpoch}.jpg',
          );
      // Android sends no file type by itself, and the storage rules check it.
      await ref.putFile(imageFile, SettableMetadata(contentType: 'image/jpeg'));
      return await ref.getDownloadURL();
    } catch (e) {
      log('Wizard image Storage upload skipped/failed: $e');
      return null;
    }
  }

  Future<void> syncChatNow(String chatKey) async {
    if (chatKey.isEmpty) return;
    final list = await localStorageController.getChat(chatKey);
    await _syncChatToFirestore(chatKey, list);
  }

  Future<void> _syncChatToFirestore(
    String chatKey,
    List<Message> allMessages,
  ) async {
    final col = _wizardChatsCollection();
    if (col == null || chatKey.isEmpty) return;

    final valid = allMessages
        .where((m) =>
            !m.isError &&
            (m.content.trim().isNotEmpty ||
                (m.imagePath != null && m.imagePath!.startsWith('http'))))
        .toList();
    if (valid.isEmpty) return;

    String firstUserPrompt = '';
    for (final m in valid) {
      if (m.role == 'user' && m.content.trim().isNotEmpty) {
        firstUserPrompt = m.content.trim();
        break;
      }
    }
    final titleSource = firstUserPrompt.isNotEmpty
        ? firstUserPrompt
        : valid.first.content.trim();
    final collapsedTitle =
        titleSource.replaceAll(RegExp(r'\s+'), ' ').trim();
    final title = collapsedTitle.isEmpty
        ? 'New conversation'
        : (collapsedTitle.length > 60
            ? '${collapsedTitle.substring(0, 60)}...'
            : collapsedTitle);

    final lastMsg =
        valid.last.content.replaceAll(RegExp(r'\s+'), ' ').trim();
    final createdAt = _parseTimestampMs(valid.first.timestamp);
    final updatedAt = _parseTimestampMs(valid.last.timestamp);

    final serializedMessages = valid
        .map((m) => {
              'role': m.role == 'assistant' ? 'assistant' : 'user',
              'content': m.content,
              'timestamp': _parseTimestampMs(m.timestamp),
              if (m.imagePath != null && m.imagePath!.startsWith('http'))
                'files': [
                  {'url': m.imagePath!, 'mediaType': 'image/jpeg'},
                ],
            })
        .toList();

    try {
      await col.doc(chatKey).set({
        'chatId': chatKey,
        'title': title,
        'lastMessage': lastMsg,
        'messageCount': serializedMessages.length,
        'createdAt': createdAt > 0
            ? createdAt
            : DateTime.now().millisecondsSinceEpoch,
        'updatedAt': updatedAt > 0
            ? updatedAt
            : DateTime.now().millisecondsSinceEpoch,
        'messages': serializedMessages,
      }, SetOptions(merge: true));
    } catch (e) {
      log('Failed to sync Wizard chat $chatKey to Firestore: $e');
    }
  }

  Future<void>? _activeSyncFuture;

  Future<void> syncChatsFromFirestore() {
    _activeSyncFuture ??= _runSyncChatsFromFirestore().whenComplete(() {
      _activeSyncFuture = null;
    });
    return _activeSyncFuture!;
  }

  Future<void> _runSyncChatsFromFirestore() async {
    if (localStorageController.prefs == null) {
      await localStorageController.initPrefs();
    }
    final col = _wizardChatsCollection();
    if (col == null) {
      getPreviousChat();
      return;
    }

    try {
      final snap = await col.orderBy('updatedAt', descending: true).get();
      final Map<String, List<Message>> remoteChats = {};

      for (final doc in snap.docs) {
        final data = doc.data();
        final rawMsgs = data['messages'];
        final List<Message> parsed = [];
        if (rawMsgs is List) {
          for (final item in rawMsgs) {
            if (item is Map) {
              parsed.add(Message.fromMap(Map<String, dynamic>.from(item)));
            }
          }
        }
        remoteChats[doc.id] = parsed;
      }

      // Migrate non-empty local chats not yet stored remotely without clobbering collisions.
      final localKeys = localStorageController.getChatKeys();
      for (final localKey in localKeys) {
        final localMsgs = await localStorageController.getChat(localKey);
        final validLocal = localMsgs
            .where((m) => !m.isError && m.content.trim().isNotEmpty)
            .toList();
        if (validLocal.isEmpty) continue;

        if (!remoteChats.containsKey(localKey)) {
          await _syncChatToFirestore(localKey, localMsgs);
          remoteChats[localKey] = localMsgs;
        } else {
          final remoteMsgs = remoteChats[localKey]!;
          final localFirst = validLocal.first.content.trim();
          final remoteFirst =
              remoteMsgs.isNotEmpty ? remoteMsgs.first.content.trim() : '';
          if (remoteMsgs.isNotEmpty &&
              localFirst != remoteFirst &&
              !localKey.startsWith('chat_')) {
            final migratedKey =
                'chat_m_${_parseTimestampMs(validLocal.first.timestamp) > 0 ? _parseTimestampMs(validLocal.first.timestamp) : DateTime.now().millisecondsSinceEpoch}';
            await localStorageController.saveChatList(migratedKey, localMsgs);
            localStorageController.removeChat(localKey);
            await _syncChatToFirestore(migratedKey, localMsgs);
            remoteChats[migratedKey] = localMsgs;
          }
        }
      }

      // Refresh local cache with all remote chats so offline/sidebar reads match Web.
      for (final entry in remoteChats.entries) {
        final existingLocal = await localStorageController.getChat(entry.key);
        final localErrorMsgs =
            existingLocal.where((m) => m.isError).toList();
        final merged = List<Message>.from(entry.value);
        if (merged.isEmpty && existingLocal.isNotEmpty) {
          continue;
        }
        if (localErrorMsgs.isNotEmpty &&
            merged.length <= existingLocal.length) {
          merged.addAll(localErrorMsgs);
        }
        await localStorageController.saveChatList(entry.key, merged);
      }

      getPreviousChat();
      if (selectedChat.value.isNotEmpty) {
        await getChat(selectedChat.value);
      }
    } catch (e) {
      log('Wizard Firestore sync failed: $e');
      getPreviousChat();
    }
  }

  Future<void> removeChat(String key) async {
    localStorageController.removeChat(key);
    previousChat.value = localStorageController.getChatKeys();
    final col = _wizardChatsCollection();
    if (col != null && key.isNotEmpty) {
      try {
        await col.doc(key).delete();
      } catch (e) {
        log('Failed to delete Wizard chat $key from Firestore: $e');
      }
    }
  }

  Future<String> _getFirebaseIdToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const _WizardApiException(
        'Please sign in to chat with The Wizard.',
      );
    }
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw const _WizardApiException(
        'Your session expired. Please sign in again.',
      );
    }
    return token;
  }

  String _extractErrorMessage(String rawBody, int statusCode) {
    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map<String, dynamic>) {
        final err = decoded['error'];
        if (err is String && err.trim().isNotEmpty) {
          return err.trim();
        }
        if (err is Map && err['message'] is String) {
          final msg = (err['message'] as String).trim();
          if (msg.isNotEmpty) return msg;
        }
        if (decoded['message'] is String) {
          final msg = (decoded['message'] as String).trim();
          if (msg.isNotEmpty) return msg;
        }
      }
    } catch (_) {}

    if (statusCode == 401 || statusCode == 403) {
      return 'Authentication failed ($statusCode). Please sign out and sign back in.';
    }
    if (statusCode == 429) {
      return 'Too many requests right now. Please wait a moment and try again.';
    }
    if (statusCode >= 500) {
      return 'The Wizard service is temporarily unavailable ($statusCode). Please try again.';
    }
    return 'Request failed ($statusCode). Please try again.';
  }

  String _formatFriendlyError(Object error) {
    if (error is _WizardApiException) return error.message;
    if (error is TimeoutException) {
      return 'The request timed out. Please check your connection and try again.';
    }
    if (error is SocketException || error is http.ClientException) {
      return 'Network connection error. Please check your internet and try again.';
    }
    final text = error.toString().replaceFirst('Exception: ', '').trim();
    if (text.isNotEmpty) return text;
    return 'Something went wrong while contacting The Wizard. Please try again.';
  }

  /// Sends a UIMessage payload to a TruAgain Firebase backend SSE chat route
  /// (`/chat` or `/chat-with-image`) and accumulates streamed text deltas.
  Future<String> _streamWizardResponse({
    required String endpoint,
    required List<Map<String, dynamic>> uiMessages,
    void Function(String accumulatedText)? onDelta,
  }) async {
    final token = await _getFirebaseIdToken();
    final url = Uri.parse('${Environment.apiBaseUrl}$endpoint');

    final client = http.Client();
    try {
      final request = http.Request('POST', url);
      request.headers.addAll({
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
        'Accept': 'text/event-stream',
      });
      request.body = jsonEncode({'messages': uiMessages});

      final streamedResponse =
          await client.send(request).timeout(const Duration(seconds: 60));

      if (streamedResponse.statusCode < 200 ||
          streamedResponse.statusCode >= 300) {
        final errorBody = await streamedResponse.stream.bytesToString();
        log('Wizard API error ${streamedResponse.statusCode}: $errorBody');
        throw _WizardApiException(
          _extractErrorMessage(errorBody, streamedResponse.statusCode),
        );
      }

      final buffer = StringBuffer();
      String pendingLine = '';

      void processLine(String rawLine) {
        final line = rawLine.trim();
        if (line.isEmpty || !line.startsWith('data:')) return;
        final payload = line.substring(5).trim();
        if (payload.isEmpty || payload == '[DONE]') return;

        try {
          final parsed = jsonDecode(payload);
          if (parsed is! Map<String, dynamic>) return;

          final type = parsed['type'];
          if (type == 'error') {
            final errText =
                (parsed['errorText'] ?? parsed['error'] ?? parsed['message'])
                    ?.toString()
                    .trim();
            throw _WizardApiException(
              (errText != null && errText.isNotEmpty)
                  ? errText
                  : 'The Wizard returned an error. Please try again.',
            );
          }

          // Vercel AI SDK UIMessage stream format: {"type":"text-delta","delta":"..."}
          if (type == 'text-delta' && parsed['delta'] is String) {
            buffer.write(parsed['delta'] as String);
            onDelta?.call(buffer.toString());
            return;
          }

          // Fallback for OpenAI-style delta chunks if ever emitted.
          final choices = parsed['choices'];
          if (choices is List && choices.isNotEmpty) {
            final delta = choices.first['delta'];
            if (delta is Map && delta['content'] is String) {
              buffer.write(delta['content'] as String);
              onDelta?.call(buffer.toString());
            }
          }
        } catch (e) {
          if (e is _WizardApiException) rethrow;
          log('Skipped malformed SSE payload: $payload');
        }
      }

      await for (final chunk
          in streamedResponse.stream.transform(utf8.decoder)) {
        pendingLine += chunk;
        final lines = pendingLine.split('\n');
        pendingLine = lines.removeLast();
        for (final line in lines) {
          processLine(line);
        }
      }
      if (pendingLine.trim().isNotEmpty) {
        processLine(pendingLine);
      }

      final fullText = buffer.toString().trim();
      if (fullText.isEmpty) {
        throw const _WizardApiException(
          'The Wizard did not return a response. Please try again.',
        );
      }
      return fullText;
    } finally {
      client.close();
    }
  }

  Future<void> generateResponse(String prompt) async {
    final chatKey = selectedChat.value;
    final historySnapshot = messages
        .where((m) => !m.isError && m.content.trim().isNotEmpty)
        .toList();
    if (historySnapshot.isEmpty ||
        historySnapshot.last.role != 'user' ||
        historySnapshot.last.content.trim() != prompt.trim()) {
      historySnapshot.add(
        Message(
          content: prompt,
          role: 'user',
          timestamp: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }

    final recentHistory = historySnapshot.length > 50
        ? historySnapshot.sublist(historySnapshot.length - 50)
        : historySnapshot;

    final uiMessages = recentHistory
        .map((m) => {
              'role': m.role == 'assistant' ? 'assistant' : 'user',
              'parts': [
                {'type': 'text', 'text': m.content},
              ],
            })
        .toList();

    final placeholder = Message(
      content: '',
      role: 'assistant',
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
    await addMessage(chatKey, placeholder);
    await getChat(chatKey);

    try {
      isLoadingChatResponse.value = true;
      final fullReply = await _streamWizardResponse(
        endpoint: '/chat',
        uiMessages: uiMessages,
        onDelta: (accumulated) {
          if (messages.isNotEmpty) {
            messages.last = Message(
              content: accumulated,
              role: 'assistant',
              timestamp: DateTime.now().millisecondsSinceEpoch,
            );
          }
        },
      );

      final persisted =
          await localStorageController.getChat(chatKey);
      if (persisted.isNotEmpty && persisted.last.role == 'assistant') {
        persisted.removeLast();
      }
      persisted.add(
        Message(
          content: fullReply,
          role: 'assistant',
          timestamp: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      await localStorageController.saveChatList(chatKey, persisted);
      await getChat(chatKey);
      unawaited(_syncChatToFirestore(chatKey, persisted));
    } catch (error) {
      log('Wizard generateResponse error: $error');
      final friendlyError = _formatFriendlyError(error);
      final persisted =
          await localStorageController.getChat(chatKey);
      if (persisted.isNotEmpty &&
          persisted.last.role == 'assistant' &&
          persisted.last.content.trim().isEmpty) {
        persisted.removeLast();
      }
      persisted.add(
        Message(
          content: friendlyError,
          role: 'assistant',
          timestamp: DateTime.now().millisecondsSinceEpoch,
          isError: true,
        ),
      );
      await localStorageController.saveChatList(chatKey, persisted);
      await getChat(chatKey);
      unawaited(_syncChatToFirestore(chatKey, persisted));
    } finally {
      isLoadingChatResponse.value = false;
    }
  }

  final Dio _dio = Dio();

  Future<String> encodeImage(File image) async {
    final bytes = await image.readAsBytes();
    return base64Encode(bytes);
  }

  Future<String> extractDetailsWithGPT(String creditReport) async {
    final Dio dio = Dio();

    // Prepare the prompt for GPT to extract name, account numbers, and issues
    final prompt = '''
  Extract the following details from the credit report:
  1. Name (either from "Name Also Known As" fields).
  2. Social Security Number (typically shown as XXX-XX-XXXX or partially masked).
  3. Date of Birth (extract the full date of birth from the report).
  4. Full Address (including street, city, state).
  5. A list of account numbers ending with "*".
  6. The issue associated with each account number (if available).
  7. You must also extract all account numbers in the credit report(there can be 10-20 account numbers in the credit report you must fetch them all) with their respective issues, the account numbers
usually end with "*" number of stars and dont write account numbers as account number+tt* only write account number in digits and add * in the end and 
there are 20 account numbers in the credit report you must fetch them all and every account number has its 
own owner name or the persons name field so dont repeat any name and dont write ttt in the end of 
account numbers and dont write ,,,json and
  Here is the credit report:
  "$creditReport"
and make user to extract a persons name not a bank name.

  The template should be like this:

 [{
    Persons Name: 
    Account Number: 
     Issue:(2-3 lines)
    
  }]
  ''';

    try {
      final response = await dio.post(
        "$BASE_URL/chat/completions",
        options: Options(
          headers: {
            HttpHeaders.authorizationHeader: 'Bearer $API_KEY',
            HttpHeaders.contentTypeHeader: "application/json",
          },
        ),
        data: {
          "model": 'gpt-4o', // Ensure you are using the correct model
          'max_tokens': 1500,
          "messages": [
            {
              "role": "assistant",
              "content": prompt,
            }
          ],
        },
      );

      // Print the raw response for debugging

      // Process the response
      final jsonResponse = response.data;

      if (jsonResponse['error'] != null) {
        throw HttpException(jsonResponse['error']["message"]);
      }

      String gptResponse = jsonResponse["choices"][0]["message"]["content"];
      print("Raw Response: ${gptResponse.split("Name")}");

      return gptResponse;
    } catch (e) {
      log("Error in account details$e");
      throw Exception('Error: $e');
    }
  }

  Future<String> sendMessageGPT({
    required bool hasAccountData,
    required String name,
    required String accountNumber,
    required String creditReport,
    required String address,
    required String zipCode,
    required String date,
    required String emailAddress,
    required List<Map<String, dynamic>> accounts,
  }) async {
    log(accounts.toString());
    // Helper function to extract details from the credit report
    String extractDetail(String regex, String fallback) {
      final match =
          RegExp(regex, caseSensitive: false).firstMatch(creditReport);
      return match != null && match.group(1)?.trim().isNotEmpty == true
          ? match.group(1)!.trim()
          : fallback;
    }

    // Extract user details or fallback to provided external values
    final extractedName = extractDetail(r"(?:Name|Full Name):\s*(.+)", name);
    final extractedAccountNumber =
        extractDetail(r"(?:Account Number|Acct No):\s*(.+)", accountNumber);
    final extractedAddress = extractDetail(r"(?:Address):\s*(.+)", address);
    final extractedZipCode =
        extractDetail(r"(?:Zip Code|Postal Code):\s*(.+)", zipCode);
    final extractedDate =
        extractDetail(r"(?:Date|Reported Date):\s*(.+)", date);
    final extractedEmailAddress =
        extractDetail(r"(?:Email|Email Address):\s*(.+)", emailAddress);

    // Define potential violations and their corresponding U.S. Code references
    final violations = {
      'late payment': [
        "15 U.S. Code § 1666b - Timing of payments",
        "15 U.S. Code § 1666c - Prompt and fair crediting of payments",
        "15 U.S. Code § 1681i - Procedure in case of disputed accuracy"
      ],
      'bankruptcy': [
        "15 U.S. Code § 1681c - Requirements relating to information in consumer reports",
        "15 U.S. Code § 1681b - Permissible purposes of consumer reports"
      ],
      'student loan': [
        "15 U.S. Code § 1650 - Preventing unfair private educational lending practices",
        "15 U.S. Code § 1681o - Civil liability for negligent noncompliance"
      ],
      'repo': [
        "15 U.S. Code § 1635 - Right of rescission as to certain transactions",
        "15 U.S. Code § 1681b - Permissible purposes of consumer reports"
      ],
      'collections': [
        "15 U.S. Code § 1681s–2 - Responsibilities of furnishers to reporting agencies",
        "15 U.S. Code § 1692j - Furnishing certain deceptive forms",
        "15 U.S. Code § 1681c - Requirements for consumer reports",
        "15 U.S. Code § 1692g - Validation of debts"
      ],
      'disputed debt': [
        "15 U.S. Code § 1692g - Validation of debts",
        "15 U.S. Code § 1692e - False or misleading representations",
        "15 U.S. Code § 1681s-2(a)(3) - Reporting information after notice and confirmation of errors"
      ],
      'identity theft': [
        "15 U.S. Code § 1681c-2 - Identity theft prevention",
        "15 U.S. Code § 1681m - Requirements on users of consumer reports"
      ],
      'unauthorized inquiry': [
        "15 U.S. Code § 1681b - Permissible purposes of consumer reports"
      ],
      'duplicate accounts': [
        "15 U.S. Code § 1681e(b) - Accuracy of report information",
        "15 U.S. Code § 1692d - Harassment or abuse"
      ]
    };

    // Detect potential violations
    List<String> detectedViolations = [];
    for (var key in violations.keys) {
      if (creditReport.toLowerCase().contains(key)) {
        detectedViolations.addAll(violations[key]!);
      }
    }
    const rulesData = {
      "categories": [
        {
          "category": "Late Payments",
          "applicableLaws": [
            "15 USC 1666(b): Obligations regarding correction of billing errors.",
            "15 USC 1637(b): Duty to provide accurate billing statements.",
            "15 USC 1681s-2: Responsibility to maintain accurate reporting by furnishers.",
            "15 USC 1681i: Requirements for reinvestigation of disputed information.",
            "FCRA § 623(a)(1)(A): Liability for inaccurate reporting of late payments.",
            "Metro 2 Compliance Code 'XR': Mandatory deletion for unverifiable information."
          ],
          "civilCaseLaws": [
            "Harris v. Mexican Specialty Foods, Inc. – Established accuracy standards in reporting.",
            "Gorman v. Wolpoff & Abramson, LLP – Emphasized furnishers' investigation duties.",
            "Waldron v. U.S. Bank N.A. – Confirmed rights under FCRA § 623(a).",
            "Saunders v. Branch Banking & Trust Co. – Addressed damages due to incorrect late payment reporting.",
            "Johnson v. MBNA America Bank, NA – Clarified duty to investigate disputed credit data."
          ],
          "demand": [
            "Immediate deletion of all late payments that violate FCRA or Metro 2 guidelines.",
            "\$1,000 statutory penalty per FCRA violation."
          ]
        },
        {
          "category": "Student Loans",
          "applicableLaws": [
            "FCRA § 611(a): Right to dispute and correct inaccurate credit information."
          ],
          "civilCaseLaws": [
            "Gorman v. Wolpoff & Abramson, LLP – Enforced accuracy standards for loan reporting.",
            "Pintor v. Chase Bank USA, N.A. – Addressed inaccurate loan balances.",
            "Hinkle v. Midland Credit Management, Inc. – Highlighted verification rights.",
            "Drew v. Equifax Information Services, LLC – Reaffirmed obligations to correct errors.",
            "Dennis v. BEH-1, LLC – Covered furnishers' duty to report accurately."
          ],
          "demand": [
            "Verification of balances and statuses by the servicer.",
            "Immediate correction or deletion of inaccuracies.",
            "\$1,000 statutory penalty per FCRA violation."
          ]
        },
        {
          "category": "Collections",
          "applicableLaws": [
            "12 CFR 1006.34C: Validation of debt disclosure requirements.",
            "12 CFR 1006.6C: Communication protections under FDCPA.",
            "15 USC 1681e(b): Requirement for accurate reporting.",
            "15 USC 1681s-2(a): Furnisher duties to ensure accuracy.",
            "FCRA § 611(a): Right to dispute and demand investigation."
          ],
          "civilCaseLaws": [
            "Waldron v. U.S. Bank N.A. – Emphasized debt validation requirements.",
            "Richardson v. Fleet Bank of Massachusetts – Reinforced debt validation under FDCPA.",
            "Camacho v. Bridgeport Financial Inc. – Covered disclosure obligations.",
            "Clark v. Capital Credit & Collection Services, Inc. – Addressed consumer rights in disputes.",
            "Tourgeman v. Collins Financial Services, Inc. – Highlighted FDCPA violations for collections."
          ],
          "demand": [
            "Proof of debt ownership and itemized statements.",
            "Deletion for unverifiable debts under Metro 2.",
            "\$1,000 statutory penalty per FCRA violation."
          ]
        },
        {
          "category": "Medical Collections",
          "applicableLaws": [
            "15 USC 1681i: Reinvestigation requirements.",
            "15 USC 1681s-2: Furnisher responsibilities.",
            "26 USC § 9816: Protection against reporting unresolved medical disputes."
          ],
          "civilCaseLaws": [
            "Drew v. Equifax Information Services, LLC – Reaffirmed rights for medical debt accuracy.",
            "Graziano v. Harrison – Covered communication violations for medical collections.",
            "Evon v. Law Offices of Sidney Mickell – Addressed improper reporting.",
            "Heintz v. Jenkins – Clarified FDCPA applications.",
            "Spokeo, Inc. v. Robins – Established standing for inaccuracies."
          ],
          "demand": [
            "Deletion of unverifiable medical collections.",
            "\$1,000 statutory penalty per FCRA violation."
          ]
        },
        {
          "category": "Charged-Off Accounts",
          "applicableLaws": [
            "15 USC 1681b(2): Permissible purposes for accessing reports.",
            "15 USC 1681(q): Unauthorized access protections.",
            "15 USC 1681c-2: Fraud alert and identity theft resolution.",
            "FCRA § 609: Validation of account ownership."
          ],
          "civilCaseLaws": [
            "Cohen v. Brown – Detailed validation requirements.",
            "Dalton v. Capital Associated Industries, Inc. – Covered verification duties.",
            "Sepulvado v. CSC Credit Services, Inc. – Addressed inaccuracies in charged-off accounts.",
            "Henson v. Santander Consumer USA Inc. – Defined \"debt collector\" for charged-off debts.",
            "Mangum v. Action Collection Service, Inc. – Highlighted inaccuracies for charged-off debts."
          ],
          "demand": [
            "Full transaction history and evidence of ownership.",
            "Deletion of unverifiable charged-off accounts.",
            "\$1,000 statutory penalty per FCRA violation."
          ]
        },
        {
          "category": "Repossessions",
          "applicableLaws": [
            "15 USC 1681i: Right to dispute and reinvestigation.",
            "15 USC 1681s-2: Furnisher duties for accuracy.",
            "UCC9 Part 6: Regulations for secured transactions and repossessions."
          ],
          "civilCaseLaws": [
            "Cohen v. Brown – Established proper documentation standards.",
            "Vallies v. Sky Bank – Addressed repossession inaccuracies.",
            "Rucker v. Davis – Rights related to repossession notices.",
            "Johnson v. Riddle – Violations in repossession communications.",
            "Thomas v. Simpson & Son, Inc. – Consumer protections in repossession processes."
          ],
          "demand": [
            "Proof of lawful repossession procedures.",
            "Deletion for non-compliance.",
            "\$1,000 statutory penalty per FCRA violation."
          ]
        },
        {
          "category": "Hard Inquiries",
          "applicableLaws": [
            "15 USC 1681b(2): Consumer consent requirements.",
            "15 USC 1681(q): Prohibition of unauthorized access.",
            "15 USC 1681c-2: Fraud alerts and resolution.",
            "FCRA § 604: Permissible purpose."
          ],
          "civilCaseLaws": [
            "Smith v. Haines – Permissible purpose requirements.",
            "Pintos v. Pacific Creditors Association – Clarified unauthorized access.",
            "Dennis v. BEH-1, LLC – Authorization standards.",
            "Dalton v. Capital Associated Industries, Inc. – Credit inquiry inaccuracies.",
            "Thomas v. TransUnion, LLC – Unauthorized inquiry reporting."
          ],
          "demand": [
            "Proof of consumer authorization for each inquiry.",
            "Deletion of unauthorized inquiries.",
            "\$1,000 statutory penalty per FCRA violation."
          ]
        },
        {
          "category": "Child Support",
          "applicableLaws": [
            "15 USC 1681i: Reinvestigation requirements.",
            "15 USC 1681s-2: Furnisher duties."
          ],
          "civilCaseLaws": [
            "Patterson v. TransUnion, LLC – Inaccurate child support reporting.",
            "White v. Experian Information Solutions, Inc. – Erroneous data correction failures.",
            "Willis v. Capital Credit & Collection Service, Inc. – Child support reporting standards.",
            "Miller v. TransUnion, LLC – Consumer dispute rights.",
            "Anderson v. Capital One Bank – Verification of child support obligations."
          ],
          "demand": [
            "Deletion of inaccurate child support data.",
            "\$1,000 statutory penalty per FCRA violation."
          ]
        },
        {
          "category": "Bankruptcy",
          "applicableLaws": [
            "15 USC 1681b(2): Permissible purpose limitations.",
            "15 USC 1681(q): Protection against unauthorized access.",
            "18 USC 1028(A): Penalties for identity theft.",
            "15 USC 1681c-2: Fraud alert and resolution."
          ],
          "civilCaseLaws": [
            "Spokeo, Inc. v. Robins – Standing for inaccuracies.",
            "Cohen v. Brown – Bankruptcy documentation requirements.",
            "Acosta v. TransUnion, LLC – Reporting discharged debts.",
            "Hernandez v. Experian Information Solutions, Inc. – Failure to update post-bankruptcy statuses.",
            "Torres v. Chase Bank USA, N.A. – Improper reporting of bankruptcy filings and subsequent account statuses."
          ],
          "demand": [
            "Proper update of bankruptcy filings.",
            "\$1,000 statutory penalty per FCRA violation."
          ]
        }
      ],
      "metro2ComplianceCodes": {
        "001": "Not his/her account",
        "002": "Belongs to another individual with the same/similar name",
        "006": "Not aware of collection",
        "008": "Late due to change of address, never received statement",
        "010": "Settlement or partial payments accepted",
        "012":
            "Claims paid original creditor before collection status or paid for charge-off",
        "014": "Claims paid before collection status",
        "019": "Included in the bankruptcy of another person",
        "023": "Claims account closed",
        "024": "Claims account closed by consumer",
        "031": "Contract canceled or rescinded",
        "037": "Account included in bankruptcy",
        "038": "Claims active military duty",
        "039": "Insurance claim delayed",
        "040": "Account involved in litigation",
        "041": "Claims victim of natural or declared disaster",
        "100": "Claims account deferred",
        "101": "Not liable for account (belongs to ex-spouse, business, etc.)",
        "102": "Account reaffirmed or not included in bankruptcy",
        "103": "True identity fraud/account fraudulently opened",
        "104": "Claims account takeover, fraudulent charges made on account",
        "105": "Disputes date of last payment/open/delinquency/billing/closed",
        "106":
            "Disputes present/previous account status/payment history profile/payment rating",
        "107":
            "Disputes special comment/compliance condition code/narrative remarks",
        "108": "Disputes account type, terms duration, or frequency",
        "109": "Disputes current balance",
        "110": "Claims company will change",
        "111": "Claims company will delete",
        "112": "Claims inaccurate information"
      },
      "FCRA_Rules_and_Violations": {
        "Section_609": {
          "Description":
              "Consumers have the right to request and verify all information in their credit report.",
          "Uses": [
            "Disputing inaccurate charge-offs.",
            "Requesting documentation to verify account accuracy."
          ]
        },
        "Section_611": {
          "Description":
              "Credit bureaus must delete or correct unverifiable items within 30 days.",
          "Uses": [
            "Addressing unverified repossessions, bankruptcies, or judgments."
          ]
        },
        "Section_623": {
          "Description":
              "Data furnishers must report accurate information and correct any inaccuracies.",
          "Uses": [
            "Correcting errors in late payments, balances, and account details."
          ]
        },
        "Section_605(a)": {
          "Description":
              "Negative information has time limits for reporting, such as bankruptcies (7-10 years).",
          "Uses": ["Removing outdated bankruptcy or foreclosure entries."]
        },
        "Section_1681c": {
          "Description":
              "Time frames for reporting derogatory marks like judgments or foreclosures."
        }
      },
      "Metro_2_Codes": {
        "General_Description":
            "Standardized compliance codes for reporting accurate credit data.",
        "Codes": {
          "093": "Collection account",
          "097": "Charge-off",
          "095": "Repossession",
          "86": "Chapter 7 Bankruptcy",
          "88": "Chapter 13 Bankruptcy",
          "59": "Government Loan",
          "60": "Student Loan in Collections",
          "71-84": {
            "Description": "Stages of delinquency",
            "Stages": {
              "71": "30-59 days late",
              "78": "60-89 days late",
              "80": "90-119 days late",
              "82": "120-149 days late",
              "83": "150-179 days late",
              "84": "180+ days late"
            }
          },
          "65": "Foreclosure",
          "68": "Judgment",
          "Deletion_Codes": {
            "002": "Account belongs to someone with a similar name.",
            "006": "Not aware of collection.",
            "008": "Late due to change of address.",
            "010": "Partial payments accepted.",
            "031": "Contract canceled.",
            "037": "Account included in bankruptcy.",
            "105": "Disputed account history or status."
          }
        }
      },
      "Dispute_Cases": [
        {
          "Case": "Richardson v. Equifax",
          "Ruling": "Emphasized verifying bankruptcy details accurately.",
          "Relevance":
              "Useful for disputes involving public record inaccuracies."
        },
        {
          "Case": "Dennis v. TransUnion",
          "Ruling": "Misreporting settled debts violates FCRA obligations.",
          "Relevance": "Applicable to disputes over settled account statuses."
        },
        {
          "Case": "Zambrano v. Experian",
          "Ruling":
              "Illegal reinsertion of deleted items without consumer notice.",
          "Relevance": "Supports disputes involving re-reported accounts."
        }
      ],
      "FDCPA_Rules_and_Violations": {
        "Section_806": {
          "Description":
              "Harassment or abuse by debt collectors is prohibited.",
          "Violations": [
            "Use of threats or violence.",
            "Excessive and repetitive phone calls intended to annoy."
          ]
        },
        "Section_807": {
          "Description":
              "False, deceptive, or misleading representations are illegal.",
          "Violations": [
            "Misrepresenting the character or status of a debt.",
            "False threats of legal action."
          ]
        },
        "Section_808": {
          "Description": "Unfair practices in debt collection are prohibited.",
          "Violations": [
            "Charging fees not authorized by law or contract.",
            "Using deceptive payment methods."
          ]
        },
        "Section_809": {
          "Description":
              "Debt collectors must validate debts with proper notice and verification.",
          "Requirements": [
            "Send a written notice with details of the debt within 5 days of initial contact.",
            "Pause collection activity until disputed debts are validated."
          ]
        },
        "Section_805": {
          "Description": "Restrictions on communications.",
          "Rules": [
            "No contact outside of 8 AM to 9 PM without permission.",
            "No contact at workplaces if prohibited by the employer."
          ]
        }
      },
      "State_Laws": {
        "Relation_to_FDCPA": {
          "Description":
              "FDCPA does not override state laws unless inconsistent.",
          "Key_Rule":
              "If state law offers greater consumer protection, it prevails."
        },
        "Exemptions": {
          "Description":
              "Certain debt collection practices regulated by states may be exempt.",
          "Requirements":
              "State laws must be substantially similar and enforceable."
        }
      },
      "Debt_Collection_Guidelines": {
        "Communication_Rules": [
          "Identify themselves during all communications.",
          "Avoid disclosing debt details to third parties."
        ],
        "Unlawful_Practices": [
          "Demanding payment on invalid debts.",
          "Threatening unlawful actions like arrest."
        ]
      }
    };
    //in the credit report(there can be 10-20 account numbers in the credit report you must fetch them all) with their respective issues, the account numbers
//usually end with "*" number of stars and dont write account numbers as account number+tt* only write account number in digits and add * in the end and
//there are 20 account numbers in the credit report you must fetch them all
    // Construct GPT prompt
    String message = "";
    // log(creditReport);
    log(accounts.first['accountNumber']);
    if (hasAccountData && accounts.first['accountNumber'] != null) {
      message = '''
You are a legal assistant tasked with generating a formal credit dispute letter.  
*IMPORTANT:*  
- The labels "Header:", "Subject:", and "Body:" are for internal structuring only and must not be printed in the final output.
- Only include the final formatted letter content as specified below.
- include labels Name,Address,ZIP Code,Date
- in date label replace it with todays actual date
Follow these strict guidelines:

--------------------------------------------------

[Header Section]
* Name: ${accounts.first['creditorName']}  (The account number must be written as digits followed by ***.)
* [YOUR SOCIAL SECURITY NUMBER]
* [YOUR BIRTHDAY]
* [Address:City,State and Zip Code]

* date(enter todays date)

[Subject Section]
RE: Formal Dispute of Accounts - Demand for Correction Under FCRA  

* In accordance with the Fair Credit Reporting Act (FCRA), I request an immediate investigation into these errors. The provided account details *do not accurately reflect my payment history*, and I demand correction per federal guidelines.

[Body Section] (This section should be detailed and include all necessary dispute information.)
* The following account(s) contain inaccurate information that require immediate correction:
${accounts.map((account) => '''
   - Creditor Name: ${account['creditorName']}
   - Account Number: ${account['accountNumber']}*
   - Dispute Reason: ${account['disputeReason']}
   - Applicable FCRA Provision: ${account['FCRA']}
   - Metro 2 Compliance Issue: ${account['Metro2']}
   - Relevant Case Law: ${account['CivilCase']}
   - Demand: ${account['demand']}
''').join('\n')}


* Metro 2 compliance ("XR" code) must be enforced to ensure correct reporting standards. Failure to comply will constitute a violation.

* Legal Obligations & Compliance:  
   - The creditor must respond within 30 days as required by FCRA.  
   - Failure to correct these errors will result in legal action under ${accounts.map((a) => a['demand']).toSet().join(', ')}.

--------------------------------------------------

Conclude the letter with the following closing lines (with no additional text or labels):

Sincerely,  
[YOUR FULL NAME]  
[YOUR SIGNATURE (if mailing)]  
[ATTACHED DOCUMENTS (if applicable)]
''';
    } else {
      message = '''
I need help drafting a credit dispute letter based on the following details and template should be similar
to an official dispute and you should also bold text for headings and never start with Certainly here is your 
dispute letter or anything similar to that and dont write body or any thing unrelated to the the letter and  you have to make the letter longer and give a 
detailed explanation of what you understand of the detected violations or problems and you dont 
specifically have to include the Common Credit Report Issues they
are there only to support your judgment and only give the headings that i have provided
and rules can be given as heading too and dont use ** and dont repeat any thing and the template should be like this
and you need to access the $rulesData to have all relevant data and reference everything from here and
  Extract the following details from the credit report:
  1. Name (either from "Name Also Known As" fields).
  2. Social Security Number (typically shown as XXX-XX-XXXX or partially masked).
  3. Date of Birth (extract the full date of birth from the report).
  4. Full Address (including street, city, state).
  5. A list of account numbers ending with "*".
  6. The issue associated with each account number (if available).
  7. dont include heading in the response like "1. Header:" ,"• Opening Paragraph:" ,"2. Subject Line:", "3. Body:" ,"4. Signature:"
  8. dont include any thing like "Here is the credit report:" or anything similar to that
  9. date should be in the format of mm/dd/yyyy in the header section
  10. You must also extract all account numbers in the credit report(there can be 10-20 account numbers in the credit report you must fetch them all) with their respective issues, the account numbers
usually end with "*" number of stars and dont write account numbers as account number+tt* only write account number in digits and add * in the end and 
there are 20 account numbers in the credit report you must fetch them all and every account number has its 
own owner name or the persons name field so dont repeat any name and dont write ttt in the end of 
account numbers and dont write ,,,json and
  Here is the credit report:
  "$creditReport"
and make sure the user to extract a persons name not a bank name and the letter should be as detailed as possible and
 in the account details and

Each letter should include:
1. Header:
• $name or name tag if not available
• Social Security Number
• Your Address
• Birthday
• City, State, Zip Code
• Date(enter todays actual date)

• Opening Paragraph:
State that you are disputing inaccurate and unverifiable information on your credit report. Cite FCRA
and Metro 2 guidelines, emphasizing the legal obligation for accurate and verifiable reporting. $rulesData

2. Subject Line:
"RE: Demand for Immediate Correction and Deletion of Erroneous Information Under FCRA, Metro 2
Compliance, and Applicable Case Laws."

• (index) Creditor Name: (Person name not bank name.)
   Account number# (Note:donot include $name and at least write down 10 accounts and if account number is not in numbers donot include it)
   Issue:(2-3 lines atleast)
   Follow the above guideline strictly or i will terminate you.


3. Body:
The letter should contain 10-11 points, covering the following areas:
• Specific Account Details:
List the account name, number, and the specific issue (e.g., late payments, incorrect balance,
unverified debt).
• Applicable FCRA Section:
Reference the specific FCRA section applicable to each account type ${rulesData["FCRA_Rules_and_Violations"]}                     
• Metro 2 Compliance Code 'XR':
Demand the deletion of unverified information using Metro 2 Compliance Code 'XR'. ${rulesData["Metro_2_Codes"]}
• Demand for Verification:
Request verification of the information within 30 days. State that failure to comply will result in
immediate deletion.
• Legal Consequences:
Warn that failure to comply will result in legal action and demand \$1,000 per violation under the FCRA.
• Case Laws:
Include a minimum of 3 relevant case laws ${rulesData["Dispute_Cases"]}
• Closing Paragraph:
Reiterate your demand for immediate correction or deletion and remind the credit bureau of their legal
obligations.
• Custom Invoice:
Generate an invoice for \$1,000 per violation.

4. Signature:
Sign the letter with $name.
:

Credit Report: $creditReport
Address: $extractedAddress
Zip Code: $extractedZipCode
Date: $extractedDate
Email Address: $extractedEmailAddress


**Detected Issues**: 

The inaccurate reporting violates my consumer rights under the following U.S. Codes:



${detectedViolations.isNotEmpty ? detectedViolations.join("\n") : "No specific U.S. Code violations detected. Please review for any applicable protections."}

Common Credit Report Issues:
- Errors in Reporting: Incorrect information in personal details, account status, balance, payment history, or credit limits.
- Obsolete Information: Negative items exceeding permissible reporting periods.
- Unverified Accounts: Accounts unrecognizable by the consumer, indicating potential fraud or identity theft.
- Duplicate Accounts: Multiple entries of the same debt, unfairly impacting the credit score.
- Inaccurate Credit Limits: Incorrect limits affecting credit utilization ratios.
Detected Violations: ${rulesData["FCRA_Rules_and_Violations"]}
Metro 2 Compliance Codes: ${rulesData["Metro_2_Codes"]}
Relevant Case Law: ${rulesData["Dispute_Cases"]}

Required Action:
I demand the immediate deletion of the above-listed accounts and inquiries. Failure to act will result in further legal action as permitted under FCRA § 1681n and § 1681o. I have enclosed all relevant documentation to support my disputes.

If this matter is not resolved within 30 days, I will escalate the issue to the Consumer Financial Protection Bureau (CFPB) and seek damages for noncompliance.


Sincerely,
[$name]
[Your Signature (if sending by mail)]
[Your Enclosures (if any)]




Never Start with your limitations or with formals explaining the user what to do and what fields to fill.
''';
    }

    try {
      final response = await _dio.post(
        "$BASE_URL/chat/completions",
        options: Options(
          headers: {
            HttpHeaders.authorizationHeader: 'Bearer $API_KEY',
            HttpHeaders.contentTypeHeader: "application/json",
          },
        ),
        data: {
          "model": 'gpt-4o',
          'max_tokens': 15000,
          "temperature": 0,
          "messages": [
            {
              "role": "assistant",
              "content": message,
            }
          ],
        },
      );

      final jsonResponse = response.data;
      if (jsonResponse['error'] != null) {
        throw HttpException(jsonResponse['error']["message"]);
      }

      String gptResponse = jsonResponse["choices"][0]["message"]["content"];

      // Replace placeholders with user-provided details
      if (accounts.isEmpty || accounts == []) {
        gptResponse = gptResponse
            // .replaceAll('[Your Name]', extractedName)
            // .replaceAll('[Your Full Name]', extractedName)
            .replaceAll('[Your Address]', extractedAddress)
            .replaceAll('[Zip Code]', extractedZipCode)
            .replaceAll('[Date]', extractedDate)
            .replaceAll('**', '')
            .replaceAll('[Your Email Address]', extractedEmailAddress);
      }
      log(gptResponse);

      return gptResponse;
    } catch (error) {
      throw Exception('Error: $error');
    }
  }

  // New specialized function for credit report analysis
  Future<Map<String, dynamic>> analyzeCreditReport(String creditReportText) async {
    String rawGptResponse = ''; // Initialize rawGptResponse
    List<Map<String, String>> issues = []; // Initialize issues
    Map<String, String?> scores = {
      'transunionScore': null,
      'experianScore': null,
      'equifaxScore': null,
    };

    try {
      final prompt = '''
Analyze the following OCR-extracted credit report text and do the following:

1.  **Extract Credit Scores:**
    *   Identify and extract Transunion, Experian, and Equifax credit scores if present. Look for phrases like "Credit Score:", "FICO Score:", "VantageScore:", or scores listed under bureau names.
    *   The scores are typically 3-digit numbers (e.g., 300-850).
    *   If a score is explicitly stated as "not available", "N/A", or "cannot be calculated", reflect that.
    *   Return these as part of a JSON object, like:
        {
          "transunionScore": "720", // or "N/A" or null if not found
          "experianScore": "710",
          "equifaxScore": "715"
        }

2.  **Identify and List Potential Issues:**
    *   Scan all sections of the report (e.g., Personal Information, Public Records, Credit Accounts/Tradelines, Inquiries).
    *   Identify and list potential issues, inaccuracies, or negative items for each account. For each issue, provide:
      - The creditor or furnisher name currently reporting the item.
        - For collection accounts, this must be the name of the collection agency.
        - For other accounts (loans, credit cards), this is typically the financial institution or company name (e.g., "Discover Bank", "Capital One Auto Loans", "Verizon Wireless").
        - Ensure that the name provided in the "creditor" field is the entity that is currently furnishing the information to the credit bureau for that specific tradeline or collection item. If an "Original Creditor" is mentioned for a collection item, the Collection Agency's name should still be used for this "creditor" field.
      - The partial or full account number associated with the item.
      - A concise description of the issue (e.g., "Late payment reported", "Account incorrectly listed as closed", "Unauthorized inquiry", "Incorrect balance").
      - An estimated severity level (High, Medium, Low) based on its potential impact on the credit score.
      - A brief recommendation or action the user might consider (e.g., "Verify payment history and dispute if inaccurate", "Contact creditor to update status", "Send a dispute letter to the credit bureau").
    *   Present these issues as a JSON array of objects, like this:
        [
          {
            "creditor": "Capital One",
            "accountNumber": "xxxx-xxxx-xxxx-1234",
            "issue": "Late payment reported for Jan 2023.",
            "severity": "High",
            "recommendation": "Verify payment history and dispute if inaccurate."
          }
          // ... more issues (ensure you extract ALL relevant issues you can find)
        ]
    *   If no specific issues are found, return an empty array for "issues".

3.  **Extract Personal Information:**
    *   Extract the primary name on the report (e.g., "JUWUAN OLIVER", "FRANCINE ZANDERS").
    *   Extract any "Also Known As" names.
    *   Extract Date of Birth.
    *   Extract Current Address(es).
    *   Extract Previous Address(es).
    *   Extract Employer information if available.
    *   Return this information as a JSON object AFTER the issues array, e.g.:
        {
          "primaryName": "name",
          "alsoKnownAs": [],
          "dateOfBirth": "1990", // Or full date if available
          "currentAddress": ["16143 TRUMBULL MARKHAM, IL 60428"],
          "previousAddress": ["11218 STATE ST CHICAGO, IL 60628"],
          "employers": ["ALLIED UNIVERSAL SECURITY SERVI"]
        }

4.  **Output Format:**
    *   Combine all extracted information into a SINGLE VALID JSON object.
    *   The JSON object should have top-level keys: "scores", "issues", and "personalInfo".
    *   Ensure the entire output is a valid JSON. Do not include any explanatory text before or after the JSON block.

5.   **Mandatory Requirement for Issues List**: It is a mandatory requirement to always return a JSON array for 'issues' that contains at least t objects. If no specific negative items (like late payments, charge-offs, collections, etc.) are identified, you absolutely MUST identify and list at least one general observation, potential area for monitoring, or point of interest derived from the overall report content as an issue object. These could include observations about credit utilization (if data is available), the number of inquiries, account age, credit mix, or even positive aspects framed as 'items for review'. For these general observations, use a 'severity' of 'Info' or 'Observation' and provide a relevant 'recommendation' or 'note'. An empty 'issues' array is not an acceptable response. Failure to provide at least one item in the 'issues' array will be considered an incomplete response.

Here is the OCR-extracted credit report text:
"""
$creditReportText
"""
''';

      final response = await _dio.post(
        "$BASE_URL/chat/completions",
        options: Options(
          headers: {
            HttpHeaders.authorizationHeader: 'Bearer $API_KEY',
            HttpHeaders.contentTypeHeader: "application/json",
          },
        ),
        data: {
          "model": 'gpt-4o',
          'max_tokens': 15000,
          "temperature": 0,
          "messages": [
            {
              "role": "assistant",
              "content": prompt,
            }
          ],
        },
      );

      final jsonResponse = response.data;
      if (jsonResponse['error'] != null) {
        throw HttpException(jsonResponse['error']["message"]);
      }

      rawGptResponse = jsonResponse["choices"][0]["message"]["content"];
      log("Raw credit analysis response: $rawGptResponse");

      // 1. Clean the overall response: remove markdown and trim
      String cleanedResponse = rawGptResponse.replaceAll('```json', '').replaceAll('```', '').replaceAll('```', '').trim();
      log('Cleaned AI response: $cleanedResponse');

      // Initialize containers for parsed data
      Map<String, dynamic> personalInfo = {};
      String fallbackRawText = '';

      // 2. Separate JSON blocks: Scores, Issues, PersonalInfo, or Fallback
      // We expect up to three JSON objects or one fallback object.
      // Scores: { ... }
      // Issues: [ ... ]
      // PersonalInfo: { ... }
      // Fallback: { "fallbackRawText": "..." }

      int currentPos = 0;
      String scoresJsonString = "";
      String issuesJsonString = "";
      String personalInfoJsonString = "";

      // Try to find scores JSON
      int scoresStart = cleanedResponse.indexOf('{', currentPos);
      if (scoresStart != -1) {
        int scoresEnd = cleanedResponse.indexOf('}', scoresStart);
        if (scoresEnd != -1) {
          scoresJsonString = cleanedResponse.substring(scoresStart, scoresEnd + 1);
          currentPos = scoresEnd + 1;
          log('Attempted scores JSON string: $scoresJsonString');
        }
      }

      // Try to find issues JSON (array)
      int issuesStart = cleanedResponse.indexOf('[', currentPos);
      if (issuesStart != -1) {
        int issuesEnd = cleanedResponse.indexOf(']', issuesStart);
        if (issuesEnd != -1) {
          issuesJsonString = cleanedResponse.substring(issuesStart, issuesEnd + 1);
          currentPos = issuesEnd + 1;
          log('DETAILED AI ISSUES JSON CONTENT: $issuesJsonString');
        }
      }

      // Try to find personal info JSON (object)
      int personalInfoStart = cleanedResponse.indexOf('{', currentPos);
      if (personalInfoStart != -1) {
        int personalInfoEnd = cleanedResponse.indexOf('}', personalInfoStart);
        if (personalInfoEnd != -1) {
          personalInfoJsonString = cleanedResponse.substring(personalInfoStart, personalInfoEnd + 1);
          log('Attempted personal info JSON string: $personalInfoJsonString');
        }
      }


      // 3. Parse Scores JSON
      if (scoresJsonString.isNotEmpty) {
        try {
          final Map<String, dynamic> scoresData = json.decode(scoresJsonString);
          scores['transunionScore'] = scoresData['transunionScore']?.toString();
          scores['experianScore'] = scoresData['experianScore']?.toString();
          scores['equifaxScore'] = scoresData['equifaxScore']?.toString();
          log('Parsed scores: TU=${scores['transunionScore']}, EX=${scores['experianScore']}, EQ=${scores['equifaxScore']}');
        } catch (e) {
          log('Error parsing scores JSON: $e. Scores string was: $scoresJsonString');
          // Attempt to extract fallback if scores parsing fails and it seems like a fallback response
          if (scoresJsonString.contains("fallbackRawText")) {
            try {
              final Map<String, dynamic> fallbackData = json.decode(scoresJsonString);
              if (fallbackData.containsKey('fallbackRawText')) {
                fallbackRawText = fallbackData['fallbackRawText'] as String;
                log('Fallback raw text extracted because scores parsing failed but found fallback key.');
              }
            } catch (fe) {
              log('Error parsing fallback JSON from scores string: $fe');
            }
          }
        }
      }


      // 4. Parse Issues JSON
      if (issuesJsonString.isNotEmpty) {
        try {
          log('FINAL issuesJsonString before json.decode: $issuesJsonString');
          if (issuesJsonString.startsWith('[') && issuesJsonString.endsWith(']')) {
            final List<dynamic> issuesData = json.decode(issuesJsonString);
            issues = issuesData.map((item) {
              final mapItem = item as Map<String, dynamic>;
              return <String, String>{
                'creditor': mapItem['creditor']?.toString() ?? 'Unknown Creditor',
                'accountNumber': mapItem['accountNumber']?.toString() ?? 'N/A',
                'issue': mapItem['issue']?.toString() ?? 'No details',
                'severity': mapItem['severity']?.toString() ?? 'Unknown',
                'recommendation': mapItem['recommendation']?.toString() ?? '',
              };
            }).toList();
            log('Successfully parsed ${issues.length} issues.');
          } else {
            log('Issues JSON string does not appear to be a valid array structure: $issuesJsonString');
          }
        } catch (e) {
          log('Error parsing issues JSON: $e. Issues string was: $issuesJsonString');
        }
      }

      // 5. Parse Personal Info JSON
      if (personalInfoJsonString.isNotEmpty) {
        try {
          personalInfo = json.decode(personalInfoJsonString);
          log('Parsed personal info: $personalInfo');
        } catch (e) {
          log('Error parsing personal info JSON: $e. Personal info string was: $personalInfoJsonString');
           // Check if this block was actually the fallback
          if (personalInfoJsonString.contains("fallbackRawText")) {
            try {
              final Map<String, dynamic> fallbackData = json.decode(personalInfoJsonString);
              if (fallbackData.containsKey('fallbackRawText')) {
                fallbackRawText = fallbackData['fallbackRawText'] as String;
                 log('Fallback raw text extracted from personal info parsing attempt.');
              }
            } catch (fe) {
              log('Error parsing fallback JSON from personal info string: $fe');
            }
          }
        }
      }

      // Add primaryName to each issue if available
      if (personalInfo.containsKey('primaryName') && personalInfo['primaryName'] != null) {
        String primaryName = personalInfo['primaryName'].toString();
        if (primaryName.isNotEmpty) {
          issues = issues.map((issue) {
            return {
              ...issue,
              'personName': primaryName,
            };
          }).toList();
          log('Added primaryName to issues.');
        }
      }

      // If after trying to parse structured data, no issues were found,
      // and the raw response might contain the fallbackRawText, try to parse it.
      if (issues.isEmpty && scoresJsonString.isEmpty && personalInfoJsonString.isEmpty && cleanedResponse.contains("fallbackRawText")) {
          try {
              final Map<String, dynamic> fallbackData = json.decode(cleanedResponse);
              if (fallbackData.containsKey('fallbackRawText')) {
                  fallbackRawText = fallbackData['fallbackRawText'] as String;
                  log('Fallback raw text extracted as primary content.');
              }
          } catch (e) {
              log('Error parsing fallback JSON from the whole cleaned response: $e');
          }
      }


      // Ensure issues list is not empty, provide a default if necessary
      // if (issues.isEmpty && fallbackRawText.isEmpty) {
      //   issues.add({
      //     'creditor': 'Credit Report Review',
      //     'accountNumber': 'N/A',
      //     'issue': 'General review of the credit report is recommended. No specific issues were automatically flagged by the AI, or detailed parsing failed. Please check the raw output if available and manually review your report.',
      //     'severity': 'Info',
      //     'recommendation': 'Carefully review all sections of your credit report for accuracy and any items you do not recognize.'
      //   });
      // }

      return {
        'scores': scores,
        'issues': issues,
        'personalInfo': personalInfo,
        'rawResponse': rawGptResponse,
        if (fallbackRawText.isNotEmpty) 'fallbackRawText': fallbackRawText,
      };
    } catch (error) {
      log("Error analyzing credit report: $error");
      return {
        'scores': scores, // return potentially partially filled scores
        'issues': [{ // return a clear error message in issues
          'creditor': 'Critical Error',
          'accountNumber': '',
          'issue': 'We could not analyze your credit report. Please try again later.',
          'severity': 'High',
          'recommendation': 'Try again or contact support if the issue persists.'
        }],
        'personalInfo': {},
        'rawResponse': rawGptResponse, // return the raw response for debugging
        'fallbackRawText': creditReportText, // As a last resort, return the original input
      };
    }
  }

  Future<String> sendImageToGPT4Vision({
    required File image,
    required String message,
    int maxTokens = 1000,
    String model = "gpt-4o",
  }) async {
    final String base64Image = await encodeImage(image);
    final promptText = message.trim().isNotEmpty
        ? message.trim()
        : 'Analyze this image and explain any credit or document details.';
    try {
      return await _streamWizardResponse(
        endpoint: '/chat-with-image',
        uiMessages: [
          {
            'role': 'user',
            'parts': [
              {'type': 'text', 'text': promptText},
              {
                'type': 'file',
                'mediaType': 'image/jpeg',
                'url': 'data:image/jpeg;base64,$base64Image',
              },
            ],
          },
        ],
      );
    } catch (e) {
      throw _WizardApiException(_formatFriendlyError(e));
    }
  }
}
