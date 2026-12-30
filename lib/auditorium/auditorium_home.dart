import 'dart:async';
import 'dart:developer';
import 'dart:ui' show ImageFilter;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:truagain/common/tru_again_network_image.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/auditorium/book_detail_screen.dart';
import 'package:truagain/auditorium/controller/auditorium_controller.dart';
import 'package:truagain/auditorium/video_player_screen.dart';
import 'package:truagain/common/subscription_required_dialog.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/profile/controller/profile_controller.dart';

import '../frat_houuse/controller/frat_house_controller.dart';
import 'course_material_screen.dart';
import 'model/book_model.dart';
import 'model/course_model.dart';

enum _AuditoriumFilter { all, books, courses }

class Auditorium extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;

  const Auditorium({super.key, this.onSelectTab});

  @override
  State<Auditorium> createState() => _AuditoriumState();
}

class _AuditoriumState extends State<Auditorium> {
  final AuditoriumController auditoriumController =
      Get.find<AuditoriumController>();
  final PostsContoller postsContoller = Get.find<PostsContoller>();
  final ProfileController profileController = Get.find<ProfileController>();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final TextEditingController _searchController = TextEditingController();

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<List<Book>>? _booksSubscription;
  StreamSubscription<List<CourseModel>>? _coursesSubscription;

  String userId = '';
  String searchQuery = '';
  _AuditoriumFilter _filter = _AuditoriumFilter.all;

  List<Book>? _books;
  List<CourseModel>? _courses;
  bool _hasBooksError = false;
  bool _hasCoursesError = false;

  @override
  void initState() {
    super.initState();
    userId = _auth.currentUser?.uid ?? '';
    _authSubscription = _auth.authStateChanges().listen((user) {
      if (user != null) {
        if (profileController.userModel.value == null) {
          profileController
              .fetchUser()
              .then((_) => profileController.getSubscriptionStatus());
        } else {
          profileController.getSubscriptionStatus();
        }
        if (postsContoller.currentUser.value?.id != user.uid) {
          postsContoller.fetchCurrentUser(user.uid);
        }
        userId = user.uid;
      } else {
        postsContoller.currentUser.value = null;
      }
    });
    _listenToBooks();
    _listenToCourses();
  }

  void _listenToBooks() {
    _booksSubscription?.cancel();
    _booksSubscription = auditoriumController.getBooksStream().listen(
      (books) => setState(() {
        _books = books;
        _hasBooksError = false;
      }),
      onError: (Object error) {
        log('Error loading books: $error');
        setState(() => _hasBooksError = true);
      },
    );
  }

  void _listenToCourses() {
    _coursesSubscription?.cancel();
    _coursesSubscription = auditoriumController.getCourses().listen(
      (courses) => setState(() {
        _courses = courses;
        _hasCoursesError = false;
      }),
      onError: (Object error) {
        log('Error loading courses: $error');
        setState(() => _hasCoursesError = true);
      },
    );
  }

  Future<void> _onRefresh() async {
    _listenToBooks();
    _listenToCourses();
    await profileController.fetchUser();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _authSubscription?.cancel();
    _booksSubscription?.cancel();
    _coursesSubscription?.cancel();
    super.dispose();
  }

  bool _matchesSearch(String text) =>
      text.toLowerCase().contains(searchQuery.trim().toLowerCase());

  String _emptyMessage(String itemType) => searchQuery.trim().isEmpty
      ? 'No $itemType yet.'
      : 'No $itemType match "${searchQuery.trim()}".';

  bool get _hasCourseAccess {
    final user =
        postsContoller.currentUser.value ?? profileController.userModel.value;
    if (user == null) return false;
    return (user.isSubscribed && user.isSubscribedWithCourses) ||
        user.hasFreeTrial == true;
  }

  String get _firstName {
    final user =
        profileController.userModel.value ?? postsContoller.currentUser.value;
    final raw = user?.displayName ?? '';
    if (raw.trim().isEmpty || raw == 'Unnamed User') return 'Member';
    return raw.trim().split(RegExp(r'\s+')).first;
  }

  void _openCourse(CourseModel course) {
    final user =
        postsContoller.currentUser.value ?? profileController.userModel.value;
    if (user == null) {
      showTruAgainSnack(
        context,
        'Your account is still loading. Try again in a moment.',
      );
      return;
    }
    if (!_hasCourseAccess) {
      showSubscriptionRequiredDialog(
        context,
        message: 'Choose a plan that includes courses to open this one.',
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => CourseMaterialScreen(courseId: course.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showBooks =
        _filter == _AuditoriumFilter.all || _filter == _AuditoriumFilter.books;
    final showCourses = _filter == _AuditoriumFilter.all ||
        _filter == _AuditoriumFilter.courses;
    final booksCount = _books?.length;
    final coursesCount = _courses?.length;
    final totalCount = (booksCount != null && coursesCount != null)
        ? booksCount + coursesCount
        : null;

    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: TruAgainAppBar(
        showBackButton: false,
        centerTitle: false,
        showBottomDivider: true,
        titleWidget: Image.asset(
          'assets/images/brand/TruAgain_Primary_Color.png',
          height: 28.h,
          fit: BoxFit.contain,
          semanticLabel: 'TruAgain',
        ),
        actions: [
          Padding(
            padding: EdgeInsets.only(right: 14.w),
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const VideoPlayerScreen(autoPlay: true),
                ),
              ),
              icon: Icon(
                Icons.play_circle_filled_rounded,
                size: 17.sp,
                color: AppColors.confidenceBlue,
              ),
              label: Text(
                'Intro',
                style: TextStyle(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w700,
                  color: AppColors.trustNavy,
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: TruAgainUI.surfaceSoft,
                side: const BorderSide(color: TruAgainUI.border),
                padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 6.h),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999.r),
                ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.confidenceBlue,
        onRefresh: _onRefresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Clean, breathable greeting + search banner
            SliverToBoxAdapter(
              child: Obx(() {
                profileController.userModel.value;
                postsContoller.currentUser.value;
                return Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.trustNavy,
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(22.r),
                    ),
                  ),
                  padding: EdgeInsets.fromLTRB(16.w, 18.h, 16.w, 20.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome back, $_firstName',
                        style: TextStyle(
                          fontSize: 22.sp,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.3,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        'Browse your guides, courses, and credit resources.',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: const Color(0xFFCBD5E1),
                        ),
                      ),
                      SizedBox(height: 14.h),
                      Container(
                        height: 44.h,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: TextField(
                          controller: _searchController,
                          onChanged: (query) =>
                              setState(() => searchQuery = query),
                          textInputAction: TextInputAction.search,
                          style: TextStyle(
                            fontSize: 13.5.sp,
                            color: AppColors.trustNavy,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Search books or courses...',
                            hintStyle: TextStyle(
                              fontSize: 13.sp,
                              color: TruAgainUI.hint,
                            ),
                            border: InputBorder.none,
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              size: 19.sp,
                              color: TruAgainUI.textSecondary,
                            ),
                            suffixIcon: searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 18.sp,
                                      color: TruAgainUI.textSecondary,
                                    ),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => searchQuery = '');
                                    },
                                  )
                                : null,
                            contentPadding:
                                EdgeInsets.symmetric(vertical: 11.h),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),

            // Clean filter pills with catalog totals (All, Books, Courses)
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 2.h),
                child: Row(
                  children: [
                    _FilterPill(
                      label: 'All',
                      count: totalCount,
                      selected: _filter == _AuditoriumFilter.all,
                      onTap: () =>
                          setState(() => _filter = _AuditoriumFilter.all),
                    ),
                    SizedBox(width: 8.w),
                    _FilterPill(
                      label: 'Books',
                      count: booksCount,
                      selected: _filter == _AuditoriumFilter.books,
                      onTap: () =>
                          setState(() => _filter = _AuditoriumFilter.books),
                    ),
                    SizedBox(width: 8.w),
                    _FilterPill(
                      label: 'Courses',
                      count: coursesCount,
                      selected: _filter == _AuditoriumFilter.courses,
                      onTap: () =>
                          setState(() => _filter = _AuditoriumFilter.courses),
                    ),
                  ],
                ),
              ),
            ),

            if (showBooks) ...[
              const SliverToBoxAdapter(
                child: _SectionTitle(title: 'Digital Books'),
              ),
              SliverToBoxAdapter(child: _buildBooks()),
            ],

            if (showCourses) ...[
              const SliverToBoxAdapter(
                child: _SectionTitle(title: 'Video Courses'),
              ),
              _buildCourses(),
            ],

            SliverToBoxAdapter(child: SizedBox(height: 96.h)),
          ],
        ),
      ),
    );
  }

  Widget _buildBooks() {
    if (_hasBooksError) {
      return _SectionMessage(
        message: 'Books could not be loaded.',
        onRetry: _listenToBooks,
      );
    }
    final books = _books
        ?.where((book) =>
            _matchesSearch(book.name) || _matchesSearch(book.author))
        .toList();
    if (books != null && books.isEmpty) {
      return _SectionMessage(message: _emptyMessage('books'));
    }
    return SizedBox(
      height: BookCard.height(context),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 16.w),
        itemCount: books?.length ?? 3,
        separatorBuilder: (_, __) => SizedBox(width: 14.w),
        itemBuilder: (context, index) => books == null
            ? _LoadingBox(width: BookCard.width)
            : BookCard(book: books[index], userId: userId),
      ),
    );
  }

  Widget _buildCourses() {
    if (_hasCoursesError) {
      return SliverToBoxAdapter(
        child: _SectionMessage(
          message: 'Courses could not be loaded.',
          onRetry: _listenToCourses,
        ),
      );
    }
    final courses = _courses
        ?.where((course) =>
            _matchesSearch(course.title) ||
            _matchesSearch(course.description))
        .toList();
    if (courses != null && courses.isEmpty) {
      return SliverToBoxAdapter(
        child: _SectionMessage(message: _emptyMessage('courses')),
      );
    }
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      sliver: SliverList.separated(
        itemCount: courses?.length ?? 3,
        separatorBuilder: (_, __) => SizedBox(height: 10.h),
        itemBuilder: (context, index) {
          if (courses == null) return _LoadingBox(height: 88.h);
          final course = courses[index];
          return Obx(() {
            postsContoller.currentUser.value;
            profileController.userModel.value;
            return CourseCard(
              course: course,
              isUnlocked: _hasCourseAccess,
              onTap: () => _openCourse(course),
            );
          });
        },
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: EdgeInsets.symmetric(horizontal: 13.w, vertical: 7.h),
        decoration: BoxDecoration(
          color: selected ? AppColors.trustNavy : Colors.white,
          borderRadius: BorderRadius.circular(999.r),
          border: Border.all(
            color: selected ? AppColors.trustNavy : TruAgainUI.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5.sp,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : TruAgainUI.textSecondary,
              ),
            ),
            if (count != null) ...[
              SizedBox(width: 6.w),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 6.5.w, vertical: 1.5.h),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.18)
                      : TruAgainUI.mutedSurface,
                  borderRadius: BorderRadius.circular(999.r),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : AppColors.trustNavy,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 18.h, 16.w, 10.h),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 17.sp,
          fontWeight: FontWeight.w800,
          color: TruAgainUI.textPrimary,
          letterSpacing: -0.2,
        ),
      ),
    );
  }
}

class _SectionMessage extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const _SectionMessage({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(20.r),
      width: double.infinity,
      decoration: TruAgainUI.cardDecoration(),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14.sp, color: TruAgainUI.textSecondary),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Try Again')),
        ],
      ),
    );
  }
}

class _LoadingBox extends StatelessWidget {
  final double? width;
  final double? height;

  const _LoadingBox({this.width, this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: TruAgainUI.mutedSurface,
        borderRadius: BorderRadius.circular(16.r),
      ),
    );
  }
}

class _CoverImage extends StatelessWidget {
  final String imageUrl;
  final IconData icon;

  const _CoverImage({
    required this.imageUrl,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: AppColors.trustNavy,
      child: Center(
        child: Icon(
          icon,
          size: 32.sp,
          color: Colors.white.withValues(alpha: 0.45),
        ),
      ),
    );
    if (imageUrl.trim().isEmpty) return fallback;
    return TruAgainNetworkImage(
      imageUrl: imageUrl,
      fit: BoxFit.fill,
      memCacheWidth: 360,
      backgroundColor: TruAgainUI.mutedSurface,
      errorWidget: fallback,
    );
  }
}

class BookCard extends StatelessWidget {
  final Book book;
  final String userId;

  const BookCard({super.key, required this.book, required this.userId});

  static double get width => 124.w;

  static double height(BuildContext context) =>
      154.h + MediaQuery.textScalerOf(context).scale(64.sp);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      clipBehavior: Clip.antiAlias,
      decoration: TruAgainUI.cardDecoration(radius: 13),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => BookDetailScreen(
                id: book.bookId,
                title: book.name,
                author: book.author,
                image: book.image,
                description: book.description,
                bookUrl: book.url,
                userId: userId,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 154.h,
                width: double.infinity,
                child: _CoverImage(
                  imageUrl: book.image,
                  icon: Icons.menu_book_rounded,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(9.w, 8.h, 9.w, 6.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          book.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.sp,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            color: TruAgainUI.textPrimary,
                          ),
                        ),
                      ),
                      if (book.author.trim().isNotEmpty) ...[
                        SizedBox(height: 2.h),
                        Text(
                          book.author.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5.sp,
                            color: TruAgainUI.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CourseThumbnail extends StatelessWidget {
  final String imageUrl;

  const _CourseThumbnail({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: AppColors.trustNavy,
      child: Center(
        child: Icon(
          Icons.play_lesson_rounded,
          size: 28.sp,
          color: Colors.white.withValues(alpha: 0.45),
        ),
      ),
    );
    if (imageUrl.trim().isEmpty) return fallback;

    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: AppColors.trustNavy),
        // Subtle blurred color-matched backdrop so portrait & landscape thumbnails share identical dimensions cleanly.
        ImageFiltered(
          imageFilter: ImageFilter.blur(
            sigmaX: 12,
            sigmaY: 12,
            tileMode: TileMode.clamp,
          ),
          child: TruAgainNetworkImage(
            imageUrl: imageUrl,
            fit: BoxFit.cover,
            memCacheWidth: 280,
            backgroundColor: AppColors.trustNavy,
            errorWidget: const ColoredBox(color: AppColors.trustNavy),
          ),
        ),
        ColoredBox(color: Colors.black.withValues(alpha: 0.18)),
        TruAgainNetworkImage(
          imageUrl: imageUrl,
          fit: BoxFit.contain,
          alignment: Alignment.center,
          memCacheWidth: 280,
          backgroundColor: Colors.transparent,
          errorWidget: fallback,
        ),
      ],
    );
  }
}

class CourseCard extends StatelessWidget {
  final CourseModel course;
  final VoidCallback onTap;
  final bool isUnlocked;

  const CourseCard({
    super.key,
    required this.course,
    required this.onTap,
    this.isUnlocked = true,
  });

  @override
  Widget build(BuildContext context) {
    final lessonCount = course.files.length;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: TruAgainUI.cardDecoration(radius: 14),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(10.w),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10.r),
                  child: SizedBox(
                    width: 96.w,
                    height: 72.h,
                    child: _CourseThumbnail(imageUrl: course.thumbnailURL),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        course.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5.sp,
                          fontWeight: FontWeight.w700,
                          color: TruAgainUI.textPrimary,
                          height: 1.25,
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Row(
                        children: [
                          Icon(
                            Icons.play_circle_outline_rounded,
                            size: 13.sp,
                            color: AppColors.confidenceBlue,
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            '$lessonCount ${lessonCount == 1 ? 'Lesson' : 'Lessons'}',
                            style: TextStyle(
                              fontSize: 11.5.sp,
                              fontWeight: FontWeight.w600,
                              color: AppColors.confidenceBlue,
                            ),
                          ),
                          const Spacer(),
                          if (!isUnlocked)
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 7.w,
                                vertical: 2.5.h,
                              ),
                              decoration: BoxDecoration(
                                color: TruAgainUI.goldBg,
                                borderRadius: BorderRadius.circular(999.r),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.lock_outline_rounded,
                                    size: 11.sp,
                                    color: TruAgainUI.goldText,
                                  ),
                                  SizedBox(width: 3.w),
                                  Text(
                                    'Pro',
                                    style: TextStyle(
                                      fontSize: 10.5.sp,
                                      fontWeight: FontWeight.w700,
                                      color: TruAgainUI.goldText,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Text(
                              'Unlocked',
                              style: TextStyle(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w600,
                                color: TruAgainUI.successText,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 6.w),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20.sp,
                  color: TruAgainUI.hint,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
