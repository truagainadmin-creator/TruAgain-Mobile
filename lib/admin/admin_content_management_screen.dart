import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/admin/upload_book_screen.dart';
import 'package:truagain/admin/upload_course_screen.dart';
import 'package:truagain/admin/widgets/admin_ui_components.dart';
import 'package:truagain/auditorium/model/book_model.dart';
import 'package:truagain/auditorium/course_videos.dart';
import 'package:truagain/auditorium/model/course_model.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/tru_again_network_image.dart';
import 'package:truagain/common/tru_again_ui.dart';

/// Shared mobile Content Library browser used by both the Content Hub tab and
/// the standalone Content Management route.
class AdminLibraryView extends StatefulWidget {
  final Widget? topBanner;

  const AdminLibraryView({
    super.key,
    this.topBanner,
  });

  @override
  State<AdminLibraryView> createState() => _AdminLibraryViewState();
}

class _AdminLibraryViewState extends State<AdminLibraryView> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final TextEditingController _searchController = TextEditingController();
  late final Stream<List<Book>> _booksStream = getBooksStream();
  late final Stream<List<CourseModel>> _coursesStream = getCoursesStream();

  int _selectedTab = 0; // 0 = Books, 1 = Courses
  String _searchQuery = '';
  bool _isDeleting = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Stream<List<Book>> getBooksStream() {
    return _firestore.collection('books').snapshots().map((snapshot) =>
        snapshot.docs.map((doc) => Book.fromDocument(doc)).toList());
  }

  Stream<List<CourseModel>> getCoursesStream() {
    return _firestore.collection('courses').snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        return CourseModel.fromFirestore(doc.data(), doc.id);
      }).toList();
    });
  }

  Future<void> _deleteItem(String type, String id, String title) async {
    setState(() => _isDeleting = true);
    try {
      if (type == 'courses') {
        await deleteCourse(id);
      } else {
        await _firestore.collection(type).doc(id).delete();
      }
      final storageRef = _storage.ref('$type/$title');
      final ListResult result = await storageRef.listAll();
      for (var item in result.items) {
        await item.delete();
      }
      try {
        await storageRef.delete();
      } catch (_) {}
      if (mounted) {
        showAdminSnack(
          context,
          '${type == 'books' ? 'Book' : 'Course'} deleted successfully',
          isSuccess: true,
        );
      }
    } catch (e) {
      if (mounted) {
        showAdminSnack(
          context,
          'Error deleting ${type == 'books' ? 'book' : 'course'}: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  void _confirmDelete({
    required String type,
    required String id,
    required String title,
  }) {
    final label = type == 'books' ? 'Book' : 'Course';
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TruAgainModalHeader(
              eyebrowIcon: Icons.warning_amber_rounded,
              eyebrowText: 'TruAgain Library',
              title: 'Delete $label',
              subtitle: title,
              onClose: () => Navigator.pop(dialogContext),
            ),
            Padding(
              padding: EdgeInsets.all(18.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Are you sure you want to delete "$title" from the library? This action cannot be undone.',
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      color: AdminDesign.slateText,
                      height: 1.45,
                    ),
                  ),
                  SizedBox(height: 18.h),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 42.h,
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AdminDesign.navy,
                              side: const BorderSide(
                                color: AdminDesign.cardBorder,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10.r),
                              ),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: SizedBox(
                          height: 42.h,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.pop(dialogContext);
                              _deleteItem(type, id, title);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TruAgainUI.danger,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10.r),
                              ),
                            ),
                            child: Text('Delete $label'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Book>>(
      stream: _booksStream,
      builder: (context, booksSnap) {
        return StreamBuilder<List<CourseModel>>(
          stream: _coursesStream,
          builder: (context, coursesSnap) {
            final allBooks = booksSnap.data ?? [];
            final allCourses = coursesSnap.data ?? [];

            final q = _searchQuery.trim().toLowerCase();
            final books = q.isEmpty
                ? allBooks
                : allBooks
                    .where((b) =>
                        b.name.toLowerCase().contains(q) ||
                        b.author.toLowerCase().contains(q))
                    .toList();
            final courses = q.isEmpty
                ? allCourses
                : allCourses
                    .where((c) =>
                        c.title.toLowerCase().contains(q) ||
                        c.description.toLowerCase().contains(q))
                    .toList();

            return Stack(
              children: [
                Column(
                  children: [
                    if (widget.topBanner != null) widget.topBanner!,
                    Container(
                      width: double.infinity,
                      color: Colors.white,
                      padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 10.h),
                      child: Column(
                        children: [
                          TruAgainSegmentedTabs(
                            labels: [
                              'Books (${allBooks.length})',
                              'Courses (${allCourses.length})',
                            ],
                            selectedIndex: _selectedTab,
                            onSelected: (index) =>
                                setState(() => _selectedTab = index),
                          ),
                          SizedBox(height: 10.h),
                          SizedBox(
                            height: 42.h,
                            child: TextField(
                              controller: _searchController,
                              onChanged: (val) =>
                                  setState(() => _searchQuery = val),
                              style: TextStyle(
                                fontSize: 13.5.sp,
                                color: AdminDesign.navy,
                              ),
                              decoration: TruAgainUI.inputDecoration(
                                hintText: _selectedTab == 0
                                    ? 'Search books or authors...'
                                    : 'Search courses...',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12.w,
                                  vertical: 10.h,
                                ),
                                prefixIcon: Icon(
                                  Icons.search_rounded,
                                  size: 18.sp,
                                  color: AdminDesign.mutedText,
                                ),
                                suffixIcon: _searchQuery.isNotEmpty
                                    ? IconButton(
                                        icon: Icon(
                                          Icons.close_rounded,
                                          size: 17.sp,
                                          color: AdminDesign.mutedText,
                                        ),
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() => _searchQuery = '');
                                        },
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: AdminDesign.cardBorder),
                    Expanded(
                      child: _selectedTab == 0
                          ? _buildBooksList(books, booksSnap)
                          : _buildCoursesList(courses, coursesSnap),
                    ),
                  ],
                ),
                if (_isDeleting)
                  Container(
                    color: Colors.black.withValues(alpha: 0.35),
                    child: Center(
                      child: CustomLoadingIndicator(
                        size: 28.w,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildBooksList(List<Book> books, AsyncSnapshot<List<Book>> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting && !_isDeleting) {
      return Center(child: CustomLoadingIndicator(size: 25.w));
    }
    if (snapshot.hasError) {
      return Center(child: Text('Error: ${snapshot.error}'));
    }
    if (books.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(16.w),
        child: const Center(
          child: TruAgainAdminEmptyState(
            icon: Icons.menu_book_outlined,
            title: 'No Books Found',
            subtitle:
                'No matching books are currently available in The Auditorium.',
          ),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 20.h),
      itemCount: books.length,
      separatorBuilder: (_, __) => SizedBox(height: 12.h),
      itemBuilder: (context, index) {
        final book = books[index];
        return _MobileLibraryCard(
          imageUrl: book.image,
          title: book.name,
          subtitle: 'by ${book.author}',
          badgeLabel: 'PDF',
          onEdit: () => Get.toNamed('/admin/edit-book', arguments: book),
          onDelete: () => _confirmDelete(
            type: 'books',
            id: book.bookId,
            title: book.name,
          ),
        );
      },
    );
  }

  Widget _buildCoursesList(
    List<CourseModel> courses,
    AsyncSnapshot<List<CourseModel>> snapshot,
  ) {
    if (snapshot.connectionState == ConnectionState.waiting && !_isDeleting) {
      return Center(child: CustomLoadingIndicator(size: 25.w));
    }
    if (snapshot.hasError) {
      return Center(child: Text('Error: ${snapshot.error}'));
    }
    if (courses.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(16.w),
        child: const Center(
          child: TruAgainAdminEmptyState(
            icon: Icons.videocam_outlined,
            title: 'No Courses Found',
            subtitle:
                'No matching video courses are currently published in The Auditorium.',
          ),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 20.h),
      itemCount: courses.length,
      separatorBuilder: (_, __) => SizedBox(height: 12.h),
      itemBuilder: (context, index) {
        final course = courses[index];
        final count = course.files.length;
        return _MobileLibraryCard(
          imageUrl: course.thumbnailURL,
          title: course.title,
          subtitle: course.description.isNotEmpty
              ? course.description
              : 'Video training course',
          badgeLabel: '$count ${count == 1 ? 'Lesson' : 'Lessons'}',
          isGoldBadge: true,
          onEdit: () => Get.toNamed('/admin/edit-course', arguments: course),
          onDelete: () => _confirmDelete(
            type: 'courses',
            id: course.id,
            title: course.title,
          ),
        );
      },
    );
  }
}

/// Mobile-first horizontal library item card with crisp artwork, metadata & actions.
class _MobileLibraryCard extends StatelessWidget {
  final String imageUrl;
  final String title;
  final String subtitle;
  final String badgeLabel;
  final bool isGoldBadge;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _MobileLibraryCard({
    required this.imageUrl,
    required this.title,
    required this.subtitle,
    required this.badgeLabel,
    this.isGoldBadge = false,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: AdminDesign.cardDecoration(radius: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TruAgainNetworkImage(
            imageUrl: imageUrl,
            width: 84.w,
            height: 108.h,
            // Decode at thumbnail size; some originals are over 3 MB.
            // 200 is wide enough for a 16:9 picture to fill the 108 height.
            memCacheWidth:
                (200.w * MediaQuery.devicePixelRatioOf(context)).round(),
            fit: BoxFit.cover,
            borderRadius: BorderRadius.circular(10.r),
            backgroundColor: AdminDesign.mutedSurface,
            errorWidget: Container(
              width: 84.w,
              height: 108.h,
              color: AdminDesign.mutedSurface,
              child: Icon(
                Icons.broken_image_outlined,
                color: AdminDesign.mutedText,
                size: 26.sp,
              ),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5.sp,
                    fontWeight: FontWeight.w700,
                    color: AdminDesign.navy,
                    height: 1.25,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: AdminDesign.mutedText,
                    height: 1.35,
                  ),
                ),
                SizedBox(height: 10.h),
                Row(
                  children: [
                    isGoldBadge
                        ? TruAgainStatusBadge.annual(label: badgeLabel)
                        : TruAgainStatusBadge.monthly(label: badgeLabel),
                    const Spacer(),
                    OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 14.sp,
                        color: AdminDesign.blue,
                      ),
                      label: Text(
                        'Edit',
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                          color: AdminDesign.blue,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: AdminDesign.cardBorder),
                        minimumSize: Size.zero,
                        padding: EdgeInsets.symmetric(
                          horizontal: 10.w,
                          vertical: 6.h,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                    ),
                    SizedBox(width: 6.w),
                    OutlinedButton(
                      onPressed: onDelete,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: TruAgainUI.danger,
                        side: const BorderSide(color: Color(0xFFFECACA)),
                        minimumSize: Size.zero,
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.w,
                          vertical: 6.h,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        size: 16.sp,
                        color: TruAgainUI.danger,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AdminContentManagementScreen extends StatelessWidget {
  const AdminContentManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminDesign.pageBg,
      appBar: TruAgainAdminTopBar(
        showBackButton: true,
        trailingActions: [
          Padding(
            padding: EdgeInsets.only(right: 8.w),
            child: TextButton.icon(
              onPressed: () => Get.to(() => const UploadBookScreen()),
              icon: Icon(Icons.add_rounded, size: 17.sp),
              label: const Text('Book'),
              style: TextButton.styleFrom(
                foregroundColor: AdminDesign.blue,
                textStyle: TextStyle(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(right: 10.w),
            child: TextButton.icon(
              onPressed: () => Get.to(() => const UploadCourseScreen()),
              icon: Icon(Icons.add_rounded, size: 17.sp),
              label: const Text('Course'),
              style: TextButton.styleFrom(
                foregroundColor: AdminDesign.blue,
                textStyle: TextStyle(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
      body: const AdminLibraryView(
        topBanner: TruAgainAdminHeroBanner(
          eyebrowIcon: Icons.menu_book_outlined,
          eyebrowText: 'TruAgain Library',
          title: 'Content Management',
          subtitle:
              'Review, edit, or remove books and courses published in The Auditorium.',
        ),
      ),
    );
  }
}
