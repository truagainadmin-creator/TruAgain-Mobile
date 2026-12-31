import 'dart:developer';
import 'package:truagain/common/app_message.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../../auth/model/User_model.dart';
import '../models/moderation_model.dart';
import '../models/post_model.dart';

class ModerationController extends GetxController {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  // Observable variables
  var isLoading = false.obs;
  var currentUser = Rxn<UserModel>();
  var blockedUsers = <BlockedUser>[].obs;
  var reportedContent = <ContentReport>[].obs;
  
  // List of offensive words to filter
  final List<String> offensiveWords = [
    'offensive', 'hate', 'racial', 'slur', 'explicit',
    // Add more offensive words here
  ];
  
  @override
  void onInit() {
    super.onInit();
    _auth.authStateChanges().listen((user) {
      if (user != null) {
        fetchCurrentUser(user.uid);
        fetchBlockedUsers(user.uid);
      } else {
        currentUser.value = null;
        blockedUsers.clear();
      }
    });
  }
  
  Future<void> fetchCurrentUser(String uid) async {
    try {
      isLoading.value = true;
      DocumentSnapshot userDoc = await _firestore.collection('users').doc(uid).get();
      if (userDoc.exists) {
        currentUser.value = UserModel.fromMap(
          userDoc.data() as Map<String, dynamic>,
          documentId: userDoc.id,
        );
      }
    } catch (e) {
      log('Failed to fetch user data: $e');
    } finally {
      isLoading.value = false;
    }
  }
  
  // This controller can be created by the tap that uses it, so load the member
  // first instead of failing.
  Future<bool> _loadCurrentUser() async {
    final uid = _auth.currentUser?.uid;
    if (uid != null && currentUser.value?.id != uid) {
      await fetchCurrentUser(uid);
    }
    if (currentUser.value != null) return true;
    showAppMessage('Error', 'Please sign in and try again.', isError: true);
    return false;
  }

  // Fetch users blocked by the current user
  Future<void> fetchBlockedUsers(String userId) async {
    try {
      isLoading.value = true;
      QuerySnapshot snapshot = await _firestore
          .collection('blocked_users')
          .where('blockedByUserId', isEqualTo: userId)
          .get();
      
      blockedUsers.value = snapshot.docs
          .map((doc) => BlockedUser.fromMap(doc.data() as Map<String, dynamic>))
          .toList();
    } catch (e) {
      log('Error fetching blocked users: $e');
    } finally {
      isLoading.value = false;
    }
  }
  
  // Block a user
  Future<void> blockUser(String targetUserId, {String? reason}) async {
    try {
      if (!await _loadCurrentUser()) return;
      
      isLoading.value = true;
      String blockId = "${currentUser.value!.id}_$targetUserId";
      
      // Create a BlockedUser document
      BlockedUser blockedUser = BlockedUser(
        id: blockId,
        blockedByUserId: currentUser.value!.id,
        blockedUserId: targetUserId,
        blockedAt: Timestamp.now(),
        reason: reason,
      );
      
      // Add to Firebase
      await _firestore.collection('blocked_users').doc(blockId).set(blockedUser.toMap());
      
      // Update current user's blockedUsers array
      await _firestore.collection('users').doc(currentUser.value!.id).update({
        'blockedUsers': FieldValue.arrayUnion([targetUserId]),
        'following': FieldValue.arrayRemove([targetUserId]),
      });
      await _firestore.collection('users').doc(targetUserId).update({
        'followers': FieldValue.arrayRemove([currentUser.value!.id]),
      });
      
      // Update local state
      List<String> updatedBlockedUsers = List.from(currentUser.value!.blockedUsers);
      updatedBlockedUsers.add(targetUserId);
      currentUser.value = currentUser.value!.copyWith(blockedUsers: updatedBlockedUsers);
      
      // Fetch updated list of blocked users
      await fetchBlockedUsers(currentUser.value!.id);
      
      showAppMessage('Success', 'User has been blocked.');
    } catch (e) {
      showAppMessage('Error', 'Failed to block user. Please try again.', isError: true);
      log('Error blocking user: $e');
    } finally {
      isLoading.value = false;
    }
  }
  
  // Unblock a user
  Future<void> unblockUser(String targetUserId) async {
    try {
      if (!await _loadCurrentUser()) return;
      
      isLoading.value = true;
      String blockId = "${currentUser.value!.id}_$targetUserId";
      
      // Remove from Firebase
      await _firestore.collection('blocked_users').doc(blockId).delete();
      
      // Update current user's blockedUsers array
      await _firestore.collection('users').doc(currentUser.value!.id).update({
        'blockedUsers': FieldValue.arrayRemove([targetUserId])
      });
      
      // Update local state
      List<String> updatedBlockedUsers = List.from(currentUser.value!.blockedUsers);
      updatedBlockedUsers.remove(targetUserId);
      currentUser.value = currentUser.value!.copyWith(blockedUsers: updatedBlockedUsers);
      
      // Fetch updated list of blocked users
      await fetchBlockedUsers(currentUser.value!.id);
      
      showAppMessage('Success', 'User has been unblocked.');
    } catch (e) {
      showAppMessage('Error', 'Failed to unblock user. Please try again.', isError: true);
      log('Error unblocking user: $e');
    } finally {
      isLoading.value = false;
    }
  }
  
  // Check if a user is blocked
  bool isUserBlocked(String userId) {
    return currentUser.value?.blockedUsers.contains(userId) ?? false;
  }
  
  /// A post is hidden for everyone from this many reports on. firestore.rules
  /// checks the same number.
  static const _reportsToHide = 3;

  /// Saves one report and returns true when it worked. The post is hidden for
  /// this member now, and for everyone after 3 members reported it.
  Future<bool> reportContent({
    required String contentId,
    required String contentType, // "post" or "comment"
    required String reportedUserId,
    required String reason,
    required ReportType type,
  }) async {
    try {
      if (!await _loadCurrentUser()) return false;
      
      isLoading.value = true;
      String reportId = DateTime.now().millisecondsSinceEpoch.toString();
      
      // Check if content exists
      DocumentSnapshot contentSnapshot = await _firestore
          .collection(contentType == 'post' ? 'posts' : 'comments')
          .doc(contentId)
          .get();
      
      if (!contentSnapshot.exists) {
        showAppMessage('Error', 'The content you are trying to report no longer exists.', isError: true);
        return false;
      }
      
      // Check if already reported
      QuerySnapshot existingReports = await _firestore
          .collection('content_reports')
          .where('contentId', isEqualTo: contentId)
          .where('reportedByUserId', isEqualTo: currentUser.value!.id)
          .get();
      
      if (existingReports.docs.isNotEmpty) {
        showAppMessage('Already Reported', 'You have already reported this content.');
        return false;
      }
      
      // Create report
      ContentReport report = ContentReport(
        id: reportId,
        contentId: contentId,
        contentType: contentType,
        reportedByUserId: currentUser.value!.id,
        reportedUserId: reportedUserId,
        reason: reason,
        type: type,
        reportedAt: Timestamp.now(),
      );
      
      // Save the report and count it on the content in one step
      final contentRef = contentSnapshot.reference;
      await _firestore.runTransaction((transaction) async {
        final content = (await transaction.get(contentRef)).data()
            as Map<String, dynamic>;
        final reportCount = (content['reportCount'] ?? 0) + 1;
        transaction.update(contentRef, {
          'reportCount': reportCount,
          'reportedBy': FieldValue.arrayUnion([currentUser.value!.id]),
          if (content['status'] == PostStatus.approved.name &&
              reportCount >= _reportsToHide)
            'status': PostStatus.flagged.name,
        });
        transaction.set(_firestore.collection('content_reports').doc(reportId),
            report.toMap());
      });
      return true;
    } catch (e) {
      showAppMessage('Error', 'Failed to report content. Please try again.', isError: true);
      log('Error reporting content: $e');
      return false;
    } finally {
      isLoading.value = false;
    }
  }
  
  // Check text for offensive content
  bool containsOffensiveContent(String text) {
    String lowerText = text.toLowerCase();
    for (String word in offensiveWords) {
      if (lowerText.contains(word)) {
        return true;
      }
    }
    return false;
  }
  
  // Filter offensive content from a string
  String filterOffensiveContent(String text) {
    String filteredText = text;
    for (String word in offensiveWords) {
      String replacement = '*' * word.length;
      filteredText = filteredText.replaceAll(
        RegExp(word, caseSensitive: false), 
        replacement
      );
    }
    return filteredText;
  }
  
  // Get user details by user ID
  Future<Map<String, dynamic>?> getUserDetails(String userId) async {
    try {
      log('Fetching user details for userId: $userId');
      DocumentSnapshot userDoc = await _firestore.collection('public_profiles').doc(userId).get();
      
      if (userDoc.exists && userDoc.data() != null) {
        Map<String, dynamic> userData = userDoc.data() as Map<String, dynamic>;
        log('User data found: ${userData['name']}');
        return userData;
      } else {
        log('User document does not exist or is empty for userId: $userId');
        
        // As a fallback, try to find the user in the blocked_users collection
        QuerySnapshot blockedUserDocs = await _firestore
            .collection('blocked_users')
            .where('blockedUserId', isEqualTo: userId)
            .limit(1)
            .get();
        
        if (blockedUserDocs.docs.isNotEmpty) {
          String blockId = blockedUserDocs.docs.first.id;
          log('Found user in blocked_users with block ID: $blockId');
          
          // Get the name from the documents that reference this user
          // This is just a fallback measure if the user document doesn't exist
          return {
            'name': 'Blocked User ($userId)',
            'userAvatar': '',
          };
        }
      }
      
      log('Could not find any data for userId: $userId');
      return {
        'name': 'Unknown User',
        'userAvatar': '',
      };
    } catch (e) {
      log('Error fetching user details: $e');
      return {
        'name': 'Error Loading User',
        'userAvatar': '',
      };
    }
  }
  
  // Admin function: Get all pending reports
  Future<List<ContentReport>> getPendingReports() async {
    try {
      isLoading.value = true;
      QuerySnapshot snapshot = await _firestore
          .collection('content_reports')
          .where('status', isEqualTo: ReportStatus.pending.toString().split('.').last)
          .orderBy('reportedAt', descending: true)
          .get();
          
      return snapshot.docs
          .map((doc) => ContentReport.fromMap(doc.data() as Map<String, dynamic>))
          .toList();
    } catch (e) {
      log('Error fetching pending reports: $e');
      return [];
    } finally {
      isLoading.value = false;
    }
  }
  
  // Admin function: Update report status
  Future<void> updateReportStatus(String reportId, ReportStatus status, String? notes) async {
    try {
      isLoading.value = true;
      
      await _firestore.collection('content_reports').doc(reportId).update({
        'status': status.toString().split('.').last,
        'reviewedAt': Timestamp.now(),
        'reviewedByUserId': _auth.currentUser!.uid,
        'reviewNotes': notes,
      });
      
      // Get report
      DocumentSnapshot reportDoc = await _firestore
          .collection('content_reports')
          .doc(reportId)
          .get();
          
      if (reportDoc.exists) {
        ContentReport report = ContentReport.fromMap(reportDoc.data() as Map<String, dynamic>);
        
        // Update the referenced content (post or comment)
        PostStatus contentStatus = status == ReportStatus.approved 
            ? PostStatus.rejected 
            : PostStatus.approved;
            
        await _firestore
            .collection(report.contentType == 'post' ? 'posts' : 'comments')
            .doc(report.contentId)
            .update({
              'status': contentStatus.toString().split('.').last,
              'isReviewed': true,
              'reviewedAt': Timestamp.now(),
              'reviewedBy': _auth.currentUser!.uid,
            });
            
        // If report is approved (i.e., the content violated guidelines), potentially take action against user
        if (status == ReportStatus.approved) {
          // TODO: Implement user warning or banning logic
        }
      }
      
    } catch (e) {
      log('Error updating report status: $e');
    } finally {
      isLoading.value = false;
    }
  }
} 