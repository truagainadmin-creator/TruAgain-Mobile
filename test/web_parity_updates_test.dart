import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:truagain/auth/model/User_model.dart';
import 'package:truagain/common/tru_again_network_image.dart';
import 'package:truagain/frat_houuse/models/post_model.dart';

void main() {
  group('PostModel web compatibility', () {
    test('normalizes web mediaURL, mediaType, and caption when native fields are empty', () {
      final post = PostModel.fromMap({
        'id': 'web-post-1',
        'userId': 'user-1',
        'userName': 'Alex Mercer',
        'userAvatar': 'https://example.com/avatar.jpg',
        'content': '',
        'caption': 'Paid off my final card today!',
        'mediaURL': 'https://example.com/uploads/victory.png?alt=media',
        'mediaType': 'image',
        'status': 'approved',
        'createdAt': Timestamp.fromMillisecondsSinceEpoch(1700000000000),
      });

      expect(post.content, 'Paid off my final card today!');
      expect(post.mediaAttachments, hasLength(1));
      expect(
        post.mediaAttachments.first.url,
        'https://example.com/uploads/victory.png?alt=media',
      );
      expect(post.mediaAttachments.first.type, MediaType.image);
      expect(post.mediaAttachments.first.fileName, 'victory.png');
    });

    test('normalizes web video mediaType into MediaType.video', () {
      final post = PostModel.fromMap({
        'id': 'web-video-1',
        'userId': 'user-2',
        'userName': 'Jordan Lee',
        'content': 'Strategy clip',
        'mediaURL': 'https://example.com/clip.mp4',
        'mediaType': 'video',
        'status': 'approved',
      });

      expect(post.mediaAttachments, hasLength(1));
      expect(post.mediaAttachments.first.type, MediaType.video);
    });

    test('preserves native mobile mediaAttachments and content when present', () {
      final post = PostModel.fromMap({
        'id': 'mobile-post-1',
        'userId': 'user-3',
        'userName': 'Sam',
        'content': 'Native mobile content',
        'caption': 'Ignored fallback caption',
        'mediaURL': 'https://example.com/ignored.png',
        'mediaAttachments': [
          {
            'id': 'att-1',
            'url': 'https://example.com/native.png',
            'fileName': 'native.png',
            'type': 'image',
          },
        ],
        'status': 'approved',
      });

      expect(post.content, 'Native mobile content');
      expect(post.mediaAttachments, hasLength(1));
      expect(post.mediaAttachments.first.url, 'https://example.com/native.png');
    });
  });

  group('UserModel follow counts', () {
    test('fromMap falls back to documentId when id field is missing or empty', () {
      final user = UserModel.fromMap(
        {
          'id': '',
          'name': 'Web User',
          'email': 'web@example.com',
          'lastActiveAt': Timestamp.fromMillisecondsSinceEpoch(1700000000000),
        },
        documentId: 'firestore-doc-97',
      );

      expect(user.id, 'firestore-doc-97');
      expect(user.lastActiveAt, isNotNull);
    });

    test('copyWith updates following immutably while keeping followers intact', () {
      final original = UserModel(
        id: 'u1',
        name: 'Taylor',
        email: 'taylor@example.com',
        followers: const ['u2', 'u3'],
        following: const ['u2'],
      );

      final updated = original.copyWith(following: ['u2', 'u4']);

      expect(original.following, ['u2']);
      expect(updated.following, ['u2', 'u4']);
      expect(updated.followers, ['u2', 'u3']);
    });
  });

  group('TruAgainNetworkImage widget', () {
    testWidgets('renders broken image fallback when imageUrl is empty',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TruAgainNetworkImage(
              imageUrl: '',
              width: 100,
              height: 100,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    });
  });
}
