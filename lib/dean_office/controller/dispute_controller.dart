import 'dart:developer';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:truagain/dean_office/model/dispute_model.dart';
import 'package:truagain/auth/controller/api_controller.dart';
import 'package:truagain/dean_office/letter_pdf.dart';

class DisputeController extends GetxController {
  // Android sends no file type by itself, and the storage rules check it.
  static final _pdfMetadata = SettableMetadata(contentType: 'application/pdf');

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  
  // Observable list of user's disputes
  var userDisputes = <DisputeModel>[].obs;
  
  // Loading state
  var isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    fetchUserDisputes();
  }

  // Get current user ID
  String? get currentUserId => _auth.currentUser?.uid;

  // Stream of all disputes for admin
  Stream<List<DisputeModel>> getAllDisputesStream() {
    return _firestore
        .collection('disputes')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => DisputeModel.fromMap(doc.data())).toList());
  }

  // Stream of user's disputes
  Stream<List<DisputeModel>> getUserDisputesStream() {
    if (currentUserId == null) return Stream.value([]);
    
    return _firestore
        .collection('disputes')
        .where('userId', isEqualTo: currentUserId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => DisputeModel.fromMap(doc.data())).toList());
  }

  // Fetch user's disputes
  Future<void> fetchUserDisputes() async {
    if (currentUserId == null) return;
    
    try {
      isLoading.value = true;
      
      log('Fetching disputes for user: $currentUserId');
      
      final snapshot = await _firestore
          .collection('disputes')
          .where('userId', isEqualTo: currentUserId)
          .orderBy('createdAt', descending: true)
          .get();
      
      log('Found ${snapshot.docs.length} disputes');
      
      final disputes = snapshot.docs
          .map((doc) => DisputeModel.fromMap(doc.data()))
          .toList();
      
      userDisputes.value = disputes;
      
      log('Updated userDisputes with ${userDisputes.length} items');
    } catch (e) {
      log('Error fetching user disputes: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // Create a new dispute
  Future<bool> createDispute(String title, String description, String letterContent, {
    List<File>? uploadedPdfFiles,
    String? bureauAddress,
  }) async {
    if (currentUserId == null) return false;
    
    try {
      isLoading.value = true;
      
      // Get user info
      final userDoc = await _firestore.collection('users').doc(currentUserId).get();
      final userData = userDoc.data() as Map<String, dynamic>? ?? {};
      
      List<String> pdfUrls = [];
      
      // Use uploaded PDF files if provided, otherwise generate one
      if (uploadedPdfFiles != null && uploadedPdfFiles.isNotEmpty) {
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        pdfUrls = await Future.wait(
          List.generate(uploadedPdfFiles.length, (i) async {
            final pdfFilename = 'disputes/${currentUserId}_${timestamp}_$i.pdf';
            final storageRef = _storage.ref().child(pdfFilename);
            final snapshot = await storageRef.putFile(
                uploadedPdfFiles[i], _pdfMetadata);
            return snapshot.ref.getDownloadURL();
          }),
        );
      } else {
        // Generate PDF file as fallback
        final pdfFile = await createLetterPdf(letterContent);
        
        // Upload generated PDF to Firebase Storage
        final pdfFilename = 'disputes/${currentUserId}_${DateTime.now().millisecondsSinceEpoch}.pdf';
        final storageRef = _storage.ref().child(pdfFilename);
        final uploadTask = storageRef.putFile(pdfFile, _pdfMetadata);
        final snapshot = await uploadTask;
        final pdfUrl = await snapshot.ref.getDownloadURL();
        pdfUrls.add(pdfUrl);
      }

      // Create new dispute document
      final disputeId = _firestore.collection('disputes').doc().id;
      final dispute = DisputeModel(
        id: disputeId,
        userId: currentUserId!,
        userName: userData['name'] ?? 'Unknown User',
        userAvatar: userData['userAvatar'] ?? 'https://via.placeholder.com/150',
        title: title,
        description: description,
        letterContent: letterContent,
        createdAt: Timestamp.now(),
        pdfUrls: pdfUrls,
        bureauAddress: bureauAddress,
      );
      
      // Save to Firestore
      await _firestore.collection('disputes').doc(disputeId).set(dispute.toMap());
      
      // Refresh user disputes
      await fetchUserDisputes();
      
      return true;
    } catch (e) {
      log('Error creating dispute: $e');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Mails the member's letters through the server once, then marks the dispute
  /// as approved. Throws [LetterMayBeMailedException] when an earlier try may
  /// already have mailed it, and [DisputeException] for every other problem.
  Future<void> approveDispute(String disputeId, String adminComment,
      {bool mailAgain = false}) async {
    final disputeRef = _firestore.collection('disputes').doc(disputeId);
    try {
      isLoading.value = true;

      final token = await _auth.currentUser?.getIdToken();
      if (token == null) throw const DisputeException('Please log in again.');
      final dispute = await _claimMailing(disputeRef, mailAgain: mailAgain);

      final http.Response response;
      final Object? letters;
      try {
        response = await http.post(
          Uri.parse('${APIController.baseUrl}/send-dispute-letter'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'from': await _senderOf(dispute.userId),
            'to': _bureauOf(dispute.bureauAddress),
            'pdfUrls': dispute.pdfUrls,
          }),
        );
        letters = _decode(response.body)['letters'];
      } on DisputeException {
        await _releaseMailing(disputeRef);
        rethrow;
      }

      if (response.statusCode >= 400) {
        // A 4xx answer means the server refused before mailing anything.
        if (response.statusCode < 500) await _releaseMailing(disputeRef);
        final reason = _decode(response.body)['error'];
        throw DisputeException(reason is String && reason.isNotEmpty
            ? reason
            : 'The letter could not be mailed. Please try again later.');
      }
      if (letters is! List || letters.isEmpty) {
        throw const DisputeException('The mailing service sent no letter.');
      }

      try {
        await disputeRef.update({
          'status': DisputeStatus.approved.name,
          'adminComment': adminComment,
          'reviewedAt': Timestamp.now(),
          'reviewedBy': currentUserId,
          'letterId': (letters.first as Map)['id'],
          'postGridResponse': [
            for (final letter in letters.cast<Map>())
              {
                for (final key in _savedLetterFields) key: letter[key],
                'color': letter['color'] == false ? 'No' : 'Yes',
                'doubleSided': letter['doubleSided'] == false ? 'No' : 'Yes',
              },
          ],
        });
      } catch (e) {
        log('Letter mailed, but the dispute was not updated: $e');
        throw const DisputeException(
            'The letter was mailed, but the status could not be saved. Do not mail it again.');
      }
    } finally {
      isLoading.value = false;
    }
  }

  static const _savedLetterFields = [
    'id',
    'status',
    'sendDate',
    'size',
    'envelope',
    'envelopeType',
    'uploadedPDF',
    'createdAt',
    'updatedAt',
    'description',
  ];

  /// Marks the dispute as "being mailed" before anything is sent, so two
  /// approvals cannot both mail it.
  Future<DisputeModel> _claimMailing(
      DocumentReference<Map<String, dynamic>> disputeRef,
      {required bool mailAgain}) {
    return _firestore.runTransaction((transaction) async {
      final saved = (await transaction.get(disputeRef)).data();
      if (saved == null) {
        throw const DisputeException('This dispute no longer exists.');
      }
      final dispute = DisputeModel.fromMap(saved);
      if (dispute.status != DisputeStatus.pending) {
        throw DisputeException(
            'This dispute is already ${dispute.status.name}.');
      }
      if (saved['mailingStartedAt'] != null && !mailAgain) {
        throw const LetterMayBeMailedException();
      }
      transaction.update(disputeRef, {'mailingStartedAt': Timestamp.now()});
      return dispute;
    });
  }

  Future<void> _releaseMailing(DocumentReference disputeRef) => disputeRef
      .update({'mailingStartedAt': FieldValue.delete()}).catchError(
          (Object e) => log('The mailing mark was not removed: $e'));

  /// The member's own name and address, which are printed as the sender.
  Future<Map<String, String>> _senderOf(String userId) async {
    final Map<String, dynamic> member;
    try {
      final record = await _firestore.collection('users').doc(userId).get();
      member = record.data() ?? {};
    } catch (e) {
      log('The member was not loaded: $e');
      throw const DisputeException(
          "The member's details could not be loaded. Please try again.");
    }
    String text(String key) => (member[key] ?? '').toString();
    return {
      'firstName': text('name'),
      'lastName': '',
      'addressLine1': text('address'),
      'city': text('City'),
      'state': text('state'),
      'postalOrZip': text('ZIPCode'),
      'countryCode': text('countryCode').isEmpty ? 'US' : text('countryCode'),
      'phone': text('phoneNumber'),
      'email': text('email'),
    };
  }

  /// The mailing address of the bureau that the member chose.
  Map<String, String> _bureauOf(String? bureauAddress) {
    final chosen = (bureauAddress ?? '').toLowerCase();
    for (final bureau in _bureaus.entries) {
      if (chosen.contains(bureau.key)) {
        return {...bureau.value, 'countryCode': 'US'};
      }
    }
    throw const DisputeException('This dispute has no credit bureau.');
  }

  static const _bureaus = {
    'experian': {
      'companyName': 'Experian',
      'addressLine1': 'P.O. Box 4500',
      'city': 'Allen',
      'state': 'TX',
      'postalOrZip': '75013',
    },
    'transunion': {
      'companyName': 'TransUnion Consumer Solutions',
      'addressLine1': 'P.O. Box 2000',
      'city': 'Chester',
      'state': 'PA',
      'postalOrZip': '19016-2000',
    },
    'equifax': {
      'companyName': 'Equifax Information Services LLC',
      'addressLine1': 'P.O. Box 740256',
      'city': 'Atlanta',
      'state': 'GA',
      'postalOrZip': '30374-0256',
    },
  };

  Map<String, dynamic> _decode(String body) {
    try {
      return jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  // Admin reject dispute
  Future<bool> rejectDispute(String disputeId, String adminComment) async {
    try {
      isLoading.value = true;
      
      // Update dispute status
      await _firestore.collection('disputes').doc(disputeId).update({
        'status': DisputeStatus.rejected.toString().split('.').last,
        'adminComment': adminComment,
        'reviewedAt': Timestamp.now(),
        'reviewedBy': currentUserId,
      });
      
      return true;
    } catch (e) {
      log('Error rejecting dispute: $e');
      return false;
    } finally {
      isLoading.value = false;
    }
  }
}

/// A problem with a dispute, in words the admin can act on.
class DisputeException implements Exception {
  final String message;
  const DisputeException(this.message);

  @override
  String toString() => message;
}

/// An earlier approval started mailing this letter and never finished.
class LetterMayBeMailedException extends DisputeException {
  const LetterMayBeMailedException()
      : super('This letter may already have been mailed.');
}
