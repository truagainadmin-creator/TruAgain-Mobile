import 'package:cloud_firestore/cloud_firestore.dart';

class Book {
  String bookId;
  String name;
  String url;
  String image;
  String author;
  String description;

  // Constructor for manual initialization
  Book(
      {required this.bookId,
      required this.name,
      required this.url,
      required this.image,
      required this.author,
      required this.description});

  // Method to create a Book from a Firestore document snapshot
  static Book fromDocument(DocumentSnapshot doc) {
    var data = doc.data() as Map<String, dynamic>;

    return Book(
      bookId: doc.id, // Firestore document ID is used as bookId
      name: data['name'] ?? '',
      url: data['url'] ?? '',
      image: data['image'] ?? '',
      author: data['author'] ?? '',
      description: data['description'] ?? '',
    );
  }
}
