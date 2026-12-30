/// Changes to a post's saved comments. Each works on the raw saved maps, so
/// fields this app does not know about are kept.
library;

/// Copies a saved list of maps, so it can be changed safely.
List<Map<String, dynamic>> copyMaps(Object? saved) => [
      for (final item in (saved as List?) ?? const [])
        Map<String, dynamic>.from(item as Map),
    ];

Map<String, dynamic>? _findById(List<Map<String, dynamic>> items, String id) {
  for (final item in items) {
    if (item['id'] == id) return item;
  }
  return null;
}

void _toggleLike(Map<String, dynamic>? item, String userId) {
  if (item == null) return;
  final likes = List<String>.from(item['likes'] ?? const []);
  if (!likes.remove(userId)) likes.add(userId);
  item['likes'] = likes;
}

/// Adds or removes the member's like on a comment.
void toggleCommentLike(
  List<Map<String, dynamic>> comments,
  String commentId,
  String userId,
) =>
    _toggleLike(_findById(comments, commentId), userId);

/// Adds or removes the member's like on a reply.
void toggleReplyLike(
  List<Map<String, dynamic>> comments,
  String commentId,
  String replyId,
  String userId,
) {
  final comment = _findById(comments, commentId);
  if (comment == null) return;
  final replies = copyMaps(comment['replies']);
  _toggleLike(_findById(replies, replyId), userId);
  comment['replies'] = replies;
}

/// Adds a reply under a comment. Throws when the comment was removed.
void addReplyTo(
  List<Map<String, dynamic>> comments,
  String commentId,
  Map<String, dynamic> reply,
) {
  final comment = _findById(comments, commentId);
  if (comment == null) throw StateError('This comment was removed.');
  comment['replies'] = [...copyMaps(comment['replies']), reply];
}
