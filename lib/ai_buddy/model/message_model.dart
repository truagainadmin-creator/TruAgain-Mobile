class Message {
  late String role;
  late String content;
  late dynamic timestamp;
  String? imagePath;
  bool isError = false;

  Message({
    required this.content,
    required this.role,
    required this.timestamp,
    this.imagePath,
    this.isError = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'role': role,
      'content': content,
      'timestamp': timestamp,
      if (imagePath != null && imagePath!.isNotEmpty) 'imagePath': imagePath,
      if (imagePath != null && imagePath!.startsWith('http'))
        'files': [
          {'url': imagePath, 'mediaType': 'image/jpeg'},
        ],
      if (isError) 'isError': true,
    };
  }

  Message.fromMap(Map<String, dynamic> map) {
    final rawRole = (map['role'] ?? map['sender'] ?? 'assistant').toString();
    role = rawRole == 'bot' ? 'assistant' : rawRole;
    content = (map['content'] ?? map['text'] ?? '').toString();
    timestamp = map['timestamp'] ?? DateTime.now().millisecondsSinceEpoch;
    final directImage = map['imagePath']?.toString();
    if (directImage != null && directImage.isNotEmpty) {
      imagePath = directImage;
    } else if (map['files'] is List && (map['files'] as List).isNotEmpty) {
      final firstFile = (map['files'] as List).first;
      if (firstFile is Map && firstFile['url'] != null) {
        imagePath = firstFile['url'].toString();
      }
    }
    isError = map['isError'] == true;
  }
}
