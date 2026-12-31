import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:truagain/auditorium/model/course_model.dart';

// The video links live in their own record, which only members and admins can
// read. The course itself, which every signed-in user can read, keeps only the
// lesson names.
final _firestore = FirebaseFirestore.instance;
DocumentReference<Map<String, dynamic>> _videosOf(String courseId) =>
    _firestore.collection('course_videos').doc(courseId);

/// The lessons of a course with their video links.
Future<List<CourseFile>> loadCourseVideos(CourseModel course) async {
  // Courses saved before this change still hold their links.
  if (course.files.every((file) => file.url.isNotEmpty)) return course.files;
  final saved = await _videosOf(course.id).get();
  return [
    for (final file in saved.data()?['files'] as List<dynamic>? ?? [])
      CourseFile.fromMap(Map<String, dynamic>.from(file as Map)),
  ];
}

/// Saves the course and its video links together, so one never exists without
/// the other. Leave [courseId] out to add a new course.
Future<void> saveCourse(
  Map<String, dynamic> details,
  List<CourseFile> lessons, {
  String? courseId,
}) {
  final course = _firestore.collection('courses').doc(courseId);
  final batch = _firestore.batch()
    ..set(
      course,
      {
        ...details,
        'id': course.id,
        'files': [
          for (final lesson in lessons) {'title': lesson.title},
        ],
      },
      SetOptions(merge: true),
    )
    ..set(_videosOf(course.id), {
      'files': [for (final lesson in lessons) lesson.toMap()],
    });
  return batch.commit();
}

/// Deletes the course and its video links.
Future<void> deleteCourse(String courseId) {
  final batch = _firestore.batch()
    ..delete(_firestore.collection('courses').doc(courseId))
    ..delete(_videosOf(courseId));
  return batch.commit();
}
