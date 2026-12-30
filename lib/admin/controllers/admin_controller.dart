import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:truagain/frat_houuse/models/post_model.dart';

class AdminController extends GetxController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<List<PostModel>> getPostsStream() {
    return _firestore
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((query) =>
            query.docs.map((doc) => PostModel.fromMap(doc.data())).toList());
  }

  Future<bool> updatePostStatus(String postId, PostStatus newStatus) async {
    try {
      await _firestore.collection('posts').doc(postId).update({
        'status': newStatus.name,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deletePost(String postId) async {
    try {
      await _firestore.collection('posts').doc(postId).delete();
      return true;
    } catch (_) {
      return false;
    }
  }
}
