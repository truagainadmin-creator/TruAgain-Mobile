import 'dart:async';
import 'dart:developer';
import 'dart:io';
import 'package:truagain/common/app_message.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';
import 'package:truagain/profile/controller/profile_controller.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:path/path.dart' as path;
import '../../auth/model/User_model.dart';
import '../models/comment_changes.dart';
import '../models/post_model.dart';
import 'moderation_controller.dart';

class PostsContoller extends GetxController {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  List<UserModel>? users = [];
  ModerationController get _moderationController =>
      Get.isRegistered<ModerationController>()
          ? Get.find<ModerationController>()
          : Get.put(ModerationController());

  Rxn<UserModel> currentUser = Rxn<UserModel>();

  @override
  void onInit() {
    // uploadFoldersAndFilesToFirestore();
    super.onInit();
    log('in post controller init');
    _auth.authStateChanges().listen((user) {
      if (user != null) {
        fetchCurrentUser(user.uid);
      } else {
        currentUser.value = null;
      }
    });
  }

  Future<void> fetchCurrentUser(String uid) async {
    try {
      DocumentSnapshot userDoc =
          await _firestore.collection('users').doc(uid).get();
      if (userDoc.exists) {
        Map<String, dynamic> userData = userDoc.data() as Map<String, dynamic>;
        
        // Ensure following exists in the Firestore data
        if (!userData.containsKey('following')) {
          // If following doesn't exist in Firestore, add it
          await _firestore.collection('users').doc(uid).update({
            'following': []
          });
          userData['following'] = [];
        }
        
        // Create user model from the data (fallback to doc.id for web-created docs)
        currentUser.value = UserModel.fromMap(userData, documentId: userDoc.id);
        
        // Double-check to ensure following is never null
        if (currentUser.value?.following == null) {
          // Log warning
          log('WARNING: following is null after fetchCurrentUser, fixing it');
          // Fix by creating an updated model with an empty following list
          currentUser.value = currentUser.value?.copyWith(following: []);
        }
      }
    } catch (e) {
      log('Failed to fetch user data: $e');
    }
  }

  Future<void> createPost(String content, String avatar, {List<PlatformFile>? mediaFiles}) async {
    log(FirebaseAuth.instance.currentUser!.email.toString());

    if (currentUser.value == null) {
      showAppMessage('Error', 'No authenticated user.', isError: true);
      return;
    }
    log(avatar);

    String postId = (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();
    
    // Check for offensive content
    bool containsOffensive = _moderationController.containsOffensiveContent(content);
    String filteredContent = content;
    
    // If content contains offensive words, filter it based on user's preference
    if (containsOffensive) {
      // Low filter level - no filtering
      // Medium filter level - mark as potentially offensive
      // High filter level - automatically filter out offensive words
      if (currentUser.value!.contentFilterLevel == 'high') {
        filteredContent = _moderationController.filterOffensiveContent(content);
      }
    }

    // Upload media files if any
    List<MediaAttachment> mediaAttachments = [];
    if (mediaFiles != null && mediaFiles.isNotEmpty) {
      try {
        showAppMessage('Uploading', 'Uploading media files...');
        
        final uploaded = await Future.wait(
          List.generate(
            mediaFiles.length,
            (i) => _uploadMediaFile(mediaFiles[i], postId, i),
          ),
        );
        mediaAttachments.addAll(uploaded.whereType<MediaAttachment>());
      } catch (e) {
        log('Failed to upload media: $e');
        showAppMessage('Error', 'Failed to upload media. Please try again.', isError: true);
        return;
      }
    }

    PostModel post = PostModel(
      id: postId,
      userId: currentUser.value!.id,
      userName: currentUser.value!.name,
      userAvatar: avatar,
      status: containsOffensive && currentUser.value!.contentFilterLevel == 'high' 
          ? PostStatus.pending 
          : PostStatus.pending,
      content: filteredContent,
      createdAt: Timestamp.now(),
      likes: [],
      dislikes: [],
      comments: [],
      containsOffensiveContent: containsOffensive,
      mediaAttachments: mediaAttachments,
    );

    try {
      await _firestore.collection('posts').doc(postId).set(post.toMap());
      Get.back();
      showAppMessage('Success', 'Post created successfully');
    } catch (e) {
      log('Failed to create post: $e');
      showAppMessage('Error', 'Failed to create post. Please try again.', isError: true);
    }
  }

  // Helper method to upload media files to Firebase Storage
  Future<MediaAttachment?> _uploadMediaFile(PlatformFile file, String postId, int index) async {
    try {
      if (file.path == null) {
        log('File path is null for file: ${file.name}');
        return null;
      }

      // Determine media type based on file extension and mime type
      MediaType mediaType = _getMediaType(file);
      
      // Create unique filename
      String fileName = '${postId}_${index}_${file.name}';
      // The storage rules accept only names that start with the member's own id.
      String storagePath = 'post_media/${currentUser.value!.id}_$fileName';
      
      // Upload file to Firebase Storage
      File uploadFile = File(file.path!);
      TaskSnapshot uploadTask = await _storage.ref(storagePath).putFile(
          uploadFile, SettableMetadata(contentType: _getMimeType(file)));
      String downloadUrl = await uploadTask.ref.getDownloadURL();
      
      // Generate thumbnail for videos if needed
      String? thumbnailUrl;
      if (mediaType == MediaType.video) {
        // For now, we'll leave thumbnail generation for later
        // You can implement video thumbnail generation here
        thumbnailUrl = null;
      }
      
      // Create MediaAttachment object
      return MediaAttachment(
        id: '${postId}_$index',
        url: downloadUrl,
        fileName: file.name,
        type: mediaType,
        thumbnailUrl: thumbnailUrl,
        fileSize: file.size,
        mimeType: _getMimeType(file),
      );
    } catch (e) {
      log('Error uploading media file ${file.name}: $e');
      return null;
    }
  }

  // Helper method to determine media type
  MediaType _getMediaType(PlatformFile file) {
    String extension = path.extension(file.name).toLowerCase();
    
    // Image extensions
    if (['.jpg', '.jpeg', '.png', '.gif', '.bmp', '.webp'].contains(extension)) {
      return MediaType.image;
    }
    
    // Video extensions
    if (['.mp4', '.mov', '.avi', '.mkv', '.wmv', '.flv', '.webm'].contains(extension)) {
      return MediaType.video;
    }
    
    // Default to document
    return MediaType.document;
  }

  // Helper method to get mime type
  String? _getMimeType(PlatformFile file) {
    String extension = path.extension(file.name).toLowerCase();
    
    switch (extension) {
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.gif':
        return 'image/gif';
      case '.mp4':
        return 'video/mp4';
      case '.mov':
        return 'video/quicktime';
      case '.pdf':
        return 'application/pdf';
      case '.doc':
        return 'application/msword';
      case '.docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      default:
        final type = _getMediaType(file);
        if (type == MediaType.document) return null;
        return '${type.name}/${extension.substring(1)}';
    }
  }

  Stream<List<PostModel>> getPostsStream({bool approvedOnly = false}) {
    final String? currentUserId = _auth.currentUser?.uid;
    final Query<Map<String, dynamic>> baseQuery = approvedOnly
        ? _firestore
            .collection('posts')
            .where('status', isEqualTo: 'approved')
        : _firestore
            .collection('posts')
            .orderBy('createdAt', descending: true);

    if (currentUserId == null) return Stream.value([]);

    // Follows both the posts and this member's own blocks, so a blocked
    // member's posts leave the feed right away.
    List<PostModel>? allPosts;
    Set<String>? blockedIds;
    final subscriptions = <StreamSubscription>[];
    late final StreamController<List<PostModel>> controller;

    void emitVisiblePosts() {
      final posts = allPosts;
      final blocked = blockedIds;
      if (posts == null || blocked == null || controller.isClosed) return;
      controller.add(posts
          .where((post) =>
              !blocked.contains(post.userId) &&
              !post.reportedBy.contains(currentUserId))
          .toList());
    }

    controller = StreamController<List<PostModel>>(
      onListen: () {
        subscriptions.add(baseQuery.snapshots().listen((snapshot) {
          final posts = snapshot.docs
              .map((doc) => PostModel.fromMap(doc.data()))
              .toList();
          if (approvedOnly) {
            posts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          }
          allPosts = posts;
          emitVisiblePosts();
        }, onError: controller.addError));
        subscriptions.add(_firestore
            .collection('users')
            .doc(currentUserId)
            .snapshots()
            .listen((snapshot) {
          final nextBlocked =
              Set<String>.from(snapshot.data()?['blockedUsers'] ?? []);
          // Most changes to this record only save activity, so skip them.
          final previous = blockedIds;
          if (previous != null &&
              previous.length == nextBlocked.length &&
              previous.containsAll(nextBlocked)) {
            return;
          }
          blockedIds = nextBlocked;
          emitVisiblePosts();
        }, onError: controller.addError));
      },
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
      },
    );
    return controller.stream;
  }

  /// Changes a post's comments on top of the newest saved copy, so two people
  /// acting at the same time never lose a change. Fields saved by the website
  /// that this app does not use are kept.
  Future<void> _updateComments(
    String postId,
    void Function(List<Map<String, dynamic>> comments) change,
  ) async {
    final postRef = _firestore.collection('posts').doc(postId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(postRef);
      if (!snapshot.exists) throw Exception('Post does not exist.');
      final comments = copyMaps(snapshot.data()?['comments']);
      change(comments);
      transaction.update(postRef, {'comments': comments});
    });
  }

  Future<void> toggleLikeComment(String postId, String commentId) async {
    final userId = currentUser.value?.id;
    if (userId == null) {
      showAppMessage('Error', 'No authenticated user.', isError: true);
      return;
    }

    try {
      await _updateComments(
        postId,
        (comments) => toggleCommentLike(comments, commentId, userId),
      );
    } catch (e) {
      log('Failed to toggle like: $e');
      showAppMessage('Error', 'Failed to update your like. Please try again.', isError: true);
    }
  }

  Future<void> toggleLikeReply(
      String postId, String parentCommentId, String replyId) async {
    final userId = currentUser.value?.id;
    if (userId == null) {
      showAppMessage('Error', 'No authenticated user.', isError: true);
      return;
    }

    try {
      await _updateComments(
        postId,
        (comments) =>
            toggleReplyLike(comments, parentCommentId, replyId, userId),
      );
    } catch (e) {
      log('Failed to toggle like: $e');
      showAppMessage('Error', 'Failed to update your like. Please try again.', isError: true);
    }
  }

  Stream<List<CommentModel>> getCommentsStream(String postId) {
    return _firestore.collection('posts').doc(postId).snapshots().map((doc) {
      if (doc.exists && doc.data() != null) {
        List<dynamic> commentsData = doc.data()!['comments'] ?? [];
        return commentsData
            .map((commentData) => CommentModel.fromMap(commentData))
            .toList();
      }
      return [];
    });
  }

  Future<void> addReply(
      String postId, String parentCommentId, String replyText) async {
    if (currentUser.value == null) {
      showAppMessage('Error', 'No authenticated user.', isError: true);
      return;
    }

    final String replyId = _firestore.collection('posts').doc().id;

    CommentModel reply = CommentModel(
      id: replyId,
      userId: currentUser.value!.id,
      userName: currentUser.value!.name,
      userAvatar: currentUser.value!.userAvatar,
      comment: replyText,
      createdAt: Timestamp.now(),
      replies: [],
    );

    try {
      await _updateComments(
        postId,
        (comments) => addReplyTo(comments, parentCommentId, reply.toMap()),
      );
    } catch (e) {
      showAppMessage('Error', 'Failed to add reply!! Something went wrong', isError: true);
      log(e.toString());
    }
  }

  // Like a post (switches cleanly from disliked -> liked in one action)
  Future<void> likePost(String postId) async {
    final uid = _auth.currentUser?.uid ?? currentUser.value?.id;
    if (uid == null || uid.isEmpty) {
      log('likePost: No authenticated user.');
      return;
    }

    try {
      final DocumentReference postRef =
          _firestore.collection('posts').doc(postId);
      await _firestore.runTransaction((transaction) async {
        final DocumentSnapshot snapshot = await transaction.get(postRef);
        if (!snapshot.exists) {
          throw Exception('Post does not exist!');
        }

        final data = snapshot.data() as Map<String, dynamic>? ?? {};
        final List<String> likes = List<String>.from(data['likes'] ?? []);
        final List<String> dislikes = List<String>.from(data['dislikes'] ?? []);

        if (likes.contains(uid)) {
          likes.remove(uid);
        } else {
          likes.add(uid);
          dislikes.remove(uid);
        }

        transaction.update(postRef, {
          'likes': likes,
          'dislikes': dislikes,
        });
      });
    } catch (e) {
      log('Failed to like post: $e');
    }
  }

  // Dislike a post (switches cleanly from liked -> disliked in one action)
  Future<void> dislikePost(String postId) async {
    final uid = _auth.currentUser?.uid ?? currentUser.value?.id;
    if (uid == null || uid.isEmpty) {
      log('dislikePost: No authenticated user.');
      return;
    }

    try {
      final DocumentReference postRef =
          _firestore.collection('posts').doc(postId);
      await _firestore.runTransaction((transaction) async {
        final DocumentSnapshot snapshot = await transaction.get(postRef);
        if (!snapshot.exists) {
          throw Exception('Post does not exist!');
        }

        final data = snapshot.data() as Map<String, dynamic>? ?? {};
        final List<String> likes = List<String>.from(data['likes'] ?? []);
        final List<String> dislikes = List<String>.from(data['dislikes'] ?? []);

        if (dislikes.contains(uid)) {
          dislikes.remove(uid);
        } else {
          dislikes.add(uid);
          likes.remove(uid);
        }

        transaction.update(postRef, {
          'likes': likes,
          'dislikes': dislikes,
        });
      });
    } catch (e) {
      log('Failed to dislike post: $e');
    }
  }

  // Add a comment to a post
  Future<void> addComment(String postId, String comment) async {
    if (currentUser.value == null) {
      log('addComment: No authenticated user.');
      return;
    }

    try {
      // Check for offensive content
      bool containsOffensive = _moderationController.containsOffensiveContent(comment);
      String filteredComment = comment;
      
      // Filter comment based on user's preference level
      if (containsOffensive) {
        if (currentUser.value!.contentFilterLevel == 'high') {
          filteredComment = _moderationController.filterOffensiveContent(comment);
        }
      }

      final String commentId = _firestore.collection('posts').doc().id;
      CommentModel newComment = CommentModel(
        id: commentId,
        userId: currentUser.value!.id,
        userName: currentUser.value!.name,
        userAvatar: currentUser.value!.userAvatar,
        comment: filteredComment,
        createdAt: Timestamp.now(),
        containsOffensiveContent: containsOffensive,
        status: containsOffensive && currentUser.value!.contentFilterLevel == 'high'
            ? PostStatus.pending
            : PostStatus.approved,
      );

      await _updateComments(
        postId,
        (comments) => comments.add(newComment.toMap()),
      );
    } catch (e) {
      log('Failed to add comment: $e');
      showAppMessage('Error', 'Failed to add your comment. Please try again.', isError: true);
    }
  }

  Stream<List<String>> getFollowingStream(String currentUserId) {
    return _firestore
        .collection('users')
        .doc(currentUserId)
        .snapshots()
        .map((snapshot) {
      if (snapshot.exists && snapshot.data() != null) {
        return List<String>.from(snapshot.data()!['following'] ?? []);
      }
      return [];
    });
  }

  Future<void> toggleFollowUser(String targetUserId, bool isFollowing) async {
    if (currentUser.value == null) {
      showAppMessage('Error', 'No authenticated user.', isError: true);
      return;
    }

    if (currentUser.value!.id == targetUserId) {
      showAppMessage('Error', 'You cannot follow/unfollow yourself.', isError: true);
      return;
    }

    try {
      String action = isFollowing ? 'Unfollowing' : 'Following';
      log('$action user: $targetUserId');

      DocumentReference currentUserRef =
          _firestore.collection('users').doc(currentUser.value!.id);
      DocumentReference targetUserRef =
          _firestore.collection('users').doc(targetUserId);
      WriteBatch batch = _firestore.batch();

      final List<String> nextFollowing =
          List<String>.from(currentUser.value!.following);

      if (isFollowing) {
        batch.update(currentUserRef, {
          'following': FieldValue.arrayRemove([targetUserId])
        });
        batch.update(targetUserRef, {
          'followers': FieldValue.arrayRemove([currentUser.value!.id])
        });
        nextFollowing.remove(targetUserId);
      } else {
        batch.update(currentUserRef, {
          'following': FieldValue.arrayUnion([targetUserId])
        });
        batch.update(targetUserRef, {
          'followers': FieldValue.arrayUnion([currentUser.value!.id])
        });
        if (!nextFollowing.contains(targetUserId)) {
          nextFollowing.add(targetUserId);
        }
      }

      await batch.commit();

      // Replace currentUser with updated copy so Obx listeners (banner/counts) rebuild immediately
      currentUser.value =
          currentUser.value!.copyWith(following: nextFollowing);
      currentUser.refresh();

      if (Get.isRegistered<ProfileController>()) {
        final profileCtrl = Get.find<ProfileController>();
        if (profileCtrl.userModel.value != null) {
          profileCtrl.userModel.value =
              profileCtrl.userModel.value!.copyWith(following: nextFollowing);
          profileCtrl.userModel.refresh();
        }
      }

      // Update UI after successful operation
      update([targetUserId]);
    } catch (e) {
      String action = isFollowing ? 'unfollow' : 'follow';
      showAppMessage('Error', 'Failed to $action user. Please try again.', isError: true);
      log(e.toString());
    }
  }

  // Community members, without the ones this member blocked or reported.
  // Follows both the member list and this member's own blocks.
  Stream<List<UserModel>> getUsersStream() {
    final String? currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null) return Stream.value([]);

    List<UserModel>? members;
    Set<String>? blockedIds;
    final subscriptions = <StreamSubscription>[];
    late final StreamController<List<UserModel>> controller;

    Future<void> emitVisibleMembers() async {
      final allMembers = members;
      final blocked = blockedIds;
      if (allMembers == null || blocked == null) return;
      try {
        final reportedPosts = await _firestore
            .collection('posts')
            .where('reportedBy', arrayContains: currentUserId)
            .get();
        final hiddenIds = {
          ...blocked,
          for (final doc in reportedPosts.docs)
            (doc.data()['userId'] ?? '').toString().trim(),
        };
        if (controller.isClosed) return;
        controller.add(
            allMembers.where((user) => !hiddenIds.contains(user.id)).toList());
      } catch (e) {
        if (!controller.isClosed) controller.addError(e);
      }
    }

    controller = StreamController<List<UserModel>>(
      onListen: () {
        subscriptions.add(_firestore
            .collection('public_profiles')
            .snapshots()
            .listen((snapshot) {
          members = snapshot.docs
              .map((doc) => UserModel.fromMap(doc.data(), documentId: doc.id))
              .toList();
          emitVisibleMembers();
        }, onError: controller.addError));
        subscriptions.add(_firestore
            .collection('users')
            .doc(currentUserId)
            .snapshots()
            .listen((snapshot) {
          final nextBlocked =
              Set<String>.from(snapshot.data()?['blockedUsers'] ?? []);
          // Most changes to this record only save activity, so skip them.
          final previous = blockedIds;
          if (previous != null &&
              previous.length == nextBlocked.length &&
              previous.containsAll(nextBlocked)) {
            return;
          }
          blockedIds = nextBlocked;
          emitVisibleMembers();
        }, onError: controller.addError));
      },
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
      },
    );
    return controller.stream;
  }

  Future<UserModel?> getUserById(String userId) async {
    try {
      log('Fetching user with ID: $userId');
      DocumentSnapshot userSnapshot =
          await _firestore.collection('public_profiles').doc(userId).get();
      
      if (userSnapshot.exists && userSnapshot.data() != null) {
        Map<String, dynamic> userData = userSnapshot.data() as Map<String, dynamic>;
        log('Found user: ${userData['name']}');
        return UserModel.fromMap(userData, documentId: userSnapshot.id);
      } else {
        log('User document not found or empty for ID: $userId');
        
        // Check if this user has any posts that might contain their info
        QuerySnapshot postSnapshot = await _firestore
            .collection('posts')
            .where('userId', isEqualTo: userId)
            .limit(1)
            .get();
            
        if (postSnapshot.docs.isNotEmpty) {
          Map<String, dynamic> postData = postSnapshot.docs.first.data() as Map<String, dynamic>;
          log('Found user info in post: ${postData['userName']}');
          
          // Create a minimal UserModel from the post data
          return UserModel(
            id: userId,
            name: postData['userName'] ?? 'Unknown User',
            email: '',
            userAvatar: postData['userAvatar'] ?? '',
            phoneNumber: '',
            address: '',
            dateOfBirth: '',
            gender: '',
            phoneCode: '',
            isSubscribed: false,
            isSubscribedWithCourses: false,
            subscriptionId: '',
            following: [],
            followers: [],
            blockedUsers: [],
            booksPurchased: [],
            contentFilterLevel: 'medium',
          );
        }
      }
      
      log('No data found for user ID: $userId');
      return null;
    } catch (e) {
      log('Error fetching user by ID: $e');
      return null;
    }
  }

  Stream<List<Map<String, String>>> getLastTwoLikersInfo(
      List<String> likeUserIds) async* {
    List<Map<String, String>> likersInfo = [];
    int count = 0;

    // Listen to updates in the user IDs and yield the data
    for (int i = likeUserIds.length - 1; i >= 0 && count < 2; i--, count++) {
      String userId = likeUserIds[i];
      UserModel? user = await getUserById(userId); // Assuming this is async
      if (user != null) {
        likersInfo.add({
          'name': user.name,
          'avatar': user.userAvatar,
        });
      }
    }
    yield likersInfo; // Emit the list of likers
  }

  Stream<PostModel> getPostStreamById(String postId) {
    if (postId.isEmpty) {
      throw Exception('Post ID cannot be empty');
    }
    
    String? currentUserId = _auth.currentUser?.uid;
    
    // Stream transformer to check if post is from a blocked user
    return _firestore.collection('posts').doc(postId).snapshots()
      .asyncMap((doc) async {
        if (!doc.exists || doc.data() == null) {
          throw Exception('Post not found');
        }
        
        PostModel post = PostModel.fromMap(doc.data()!);
        
        // Get the current user's blocked users list
        DocumentSnapshot userDoc = await _firestore
            .collection('users')
            .doc(currentUserId)
            .get();
            
        if (userDoc.exists && userDoc.data() != null) {
          Map<String, dynamic> userData = userDoc.data() as Map<String, dynamic>;
          List<String> blockedUsers = List<String>.from(userData['blockedUsers'] ?? []);
          
          // Check if post author is blocked
          if (blockedUsers.contains(post.userId)) {
            throw Exception('This post is from a blocked user');
          }
        }
        
        return post;
      });
  }

  // Get a post by ID (non-stream version for one-time retrieval)
  Future<PostModel?> getPostById(String postId) async {
    try {
      DocumentSnapshot doc = await _firestore.collection('posts').doc(postId).get();
      if (doc.exists && doc.data() != null) {
        return PostModel.fromMap(doc.data() as Map<String, dynamic>);
      }
      return null;
    } catch (e) {
      log('Error fetching post by ID: $e');
      return null;
    }
  }

  // Filter posts to exclude those from blocked users
  Stream<List<PostModel>> getFilteredPostsStream() {
    return _firestore
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((query) {
      List<PostModel> allPosts = query.docs
          .map((doc) => PostModel.fromMap(doc.data()))
          .toList();
          
      // Filter out posts from blocked users and posts marked as rejected
      return allPosts.where((post) {
        // Exclude posts from blocked users
        bool isFromBlockedUser = currentUser.value?.blockedUsers.contains(post.userId) ?? false;
        
        // Exclude rejected posts
        bool isRejected = post.status == PostStatus.rejected;
        
        // If user has high content filter, exclude posts with offensive content
        bool filterOffensive = currentUser.value?.contentFilterLevel == 'high' && 
            post.containsOffensiveContent;
            
        return !isFromBlockedUser && !isRejected && !filterOffensive;
      }).toList();
    });
  }
}

class LikedUsers {
  final String name;
  final String avatar;

  LikedUsers({required this.name, required this.avatar});
  Map<String, dynamic> toMap() {
    return {name: '', avatar: ""};
  }
}
