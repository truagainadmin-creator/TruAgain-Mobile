import 'dart:developer';
import 'package:chewie/chewie.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/tru_again_network_image.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'course_videos.dart';
import 'model/course_model.dart';

class CourseMaterialScreen extends StatefulWidget {
  final String courseId;

  const CourseMaterialScreen({required this.courseId, super.key});

  @override
  State<CourseMaterialScreen> createState() => _CourseMaterialScreenState();
}

class _CourseMaterialScreenState extends State<CourseMaterialScreen> {
  late Future<CourseModel?> _courseDetails;
  String? _selectedFileUrl;
  String? _selectedFileTitle;
  VideoPlayerController? _videoPlayerController;
  ChewieController? _chewieController;
  bool _hasVideoError = false;
  final PdfViewerController _pdfViewerController = PdfViewerController();

  @override
  void initState() {
    super.initState();
    _courseDetails = getCourseDetails(widget.courseId);
  }

  @override
  void dispose() {
    _chewieController?.dispose();
    _videoPlayerController?.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  Future<CourseModel?> getCourseDetails(String courseId) async {
    final firestore = FirebaseFirestore.instance;
    try {
      final doc = await firestore.collection('courses').doc(courseId).get();
      if (doc.exists) {
        final course = CourseModel.fromFirestore(doc.data()!, doc.id);
        return CourseModel(
          id: course.id,
          title: course.title,
          description: course.description,
          files: await loadCourseVideos(course),
          thumbnailURL: course.thumbnailURL,
          isPurchased: course.isPurchased,
        );
      }
    } catch (error) {
      log("Error fetching course details: $error");
    }
    return null;
  }

  Future<void> _initializeVideoPlayer(String fileUrl) async {
    if (_hasVideoError) setState(() => _hasVideoError = false);
    try {
      WakelockPlus.enable();
      _chewieController?.dispose();
      _videoPlayerController?.dispose();

      _videoPlayerController =
          VideoPlayerController.networkUrl(Uri.parse(fileUrl));
      await _videoPlayerController!.initialize();

      _chewieController = ChewieController(
        videoPlayerController: _videoPlayerController!,
        autoPlay: false,
        looping: false,
        allowFullScreen: true,
        allowMuting: true,
        allowPlaybackSpeedChanging: true,
        showControlsOnInitialize: true,
        materialProgressColors: ChewieProgressColors(
          playedColor: AppColors.confidenceBlue,
          handleColor: AppColors.confidenceBlue,
          backgroundColor: Colors.grey,
          bufferedColor: Colors.grey.shade300,
        ),
        placeholder: Container(
          color: Colors.black,
          child: const Center(child: CircularProgressIndicator()),
        ),
        autoInitialize: true,
        errorBuilder: (context, errorMessage) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, color: Colors.red, size: 48),
                const SizedBox(height: 12),
                Text(
                  'Error loading video',
                  style: TextStyle(color: Colors.white, fontSize: 16.sp),
                ),
                const SizedBox(height: 6),
                Text(
                  errorMessage,
                  style: TextStyle(color: Colors.grey, fontSize: 12.sp),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        },
      );

      if (mounted) setState(() {});
    } catch (e) {
      log("Error initializing video player: $e");
      // Ignore a failure from a lesson the member has already left.
      if (mounted && _selectedFileUrl == fileUrl) {
        setState(() => _hasVideoError = true);
      }
    }
  }

  String checkFileType(String fileUrl) {
    final lower = fileUrl.toLowerCase();
    if (lower.contains('.pdf')) return "isPdf";
    if (lower.contains('.mp4') ||
        lower.contains('.mov') ||
        lower.contains('.mkv') ||
        lower.contains('.avi') ||
        lower.contains('.wmv') ||
        lower.contains('.flv') ||
        lower.contains('.webm') ||
        lower.contains('.m4v') ||
        lower.contains('.3gp') ||
        lower.contains('.ogg')) {
      return "isVideo";
    }
    if (lower.contains('.jpg') ||
        lower.contains('.jpeg') ||
        lower.contains('.png') ||
        lower.contains('.gif') ||
        lower.contains('.bmp') ||
        lower.contains('.tiff') ||
        lower.contains('.svg')) {
      return "isImage";
    }
    return "";
  }

  void _onFileSelected(String fileUrl, String title) {
    setState(() {
      _selectedFileUrl = fileUrl;
      _selectedFileTitle = title;
    });

    if (checkFileType(fileUrl) == "isVideo") {
      _initializeVideoPlayer(fileUrl);
    }
  }

  void _handleVideoBack() {
    setState(() {
      _selectedFileUrl = null;
      _selectedFileTitle = null;
      _hasVideoError = false;
      _chewieController?.dispose();
      _videoPlayerController?.dispose();
      _chewieController = null;
      _videoPlayerController = null;
    });
    WakelockPlus.disable();
  }

  Widget _buildVideoPlayer() {
    if (_chewieController == null) {
      return SizedBox(
        width: double.infinity,
        height: 240.h,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.trustNavy,
            borderRadius: BorderRadius.circular(14.r),
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (!_hasVideoError)
                  const CircularProgressIndicator(
                    color: AppColors.confidenceBlue,
                  ),
                SizedBox(height: 14.h),
                Text(
                  _hasVideoError
                      ? 'This video could not be loaded.'
                      : 'Loading lesson video...',
                  style: TextStyle(color: Colors.white, fontSize: 13.5.sp),
                ),
                if (_hasVideoError)
                  TextButton(
                    onPressed: () => _initializeVideoPlayer(_selectedFileUrl!),
                    child: const Text(
                      'Try again',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(14.r),
      child: SizedBox(
        width: double.infinity,
        height: 240.h,
        child: Chewie(controller: _chewieController!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _selectedFileUrl == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedFileUrl != null) {
          _handleVideoBack();
        }
      },
      child: Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: TruAgainAppBar(
        title: _selectedFileTitle?.isNotEmpty == true
            ? _selectedFileTitle
            : 'Course Material',
        showBottomDivider: true,
        onBackPressed: _selectedFileUrl != null ? _handleVideoBack : null,
      ),
      body: FutureBuilder<CourseModel?>(
        future: _courseDetails,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CustomLoadingIndicator(size: 26.w));
          }
          if (snapshot.hasError) {
            return const Center(
              child: Text('Could not load this course. Please try again later.'),
            );
          }
          if (!snapshot.hasData || snapshot.data == null) {
            return const Center(child: Text('Course not found'));
          }

          final course = snapshot.data!;

          return Column(
            children: [
              TruAgainNavyBanner(
                eyebrowIcon: Icons.videocam_outlined,
                eyebrowText: 'TruAgain Courses',
                title: course.title,
                subtitle:
                    '${course.files.length} ${course.files.length == 1 ? 'Lesson' : 'Lessons'} included',
              ),
              Expanded(
                child: _selectedFileUrl == null
                    ? ListView.separated(
                        padding: EdgeInsets.all(16.w),
                        itemCount: course.files.length,
                        separatorBuilder: (_, __) => SizedBox(height: 10.h),
                        itemBuilder: (context, index) {
                          final file = course.files[index];
                          final type = checkFileType(file.url);
                          final isPdf = type == "isPdf";
                          final isVideo = type == "isVideo";
                          final isImage = type == "isImage";

                          return InkWell(
                            onTap: () => _onFileSelected(file.url, file.title),
                            borderRadius: BorderRadius.circular(14.r),
                            child: Container(
                              padding: EdgeInsets.all(14.w),
                              decoration: TruAgainUI.cardDecoration(radius: 14),
                              child: Row(
                                children: [
                                  Container(
                                    width: 42.w,
                                    height: 42.w,
                                    decoration: BoxDecoration(
                                      color: TruAgainUI.blueBg,
                                      borderRadius: BorderRadius.circular(10.r),
                                    ),
                                    child: Icon(
                                      isPdf
                                          ? Icons.picture_as_pdf_outlined
                                          : isVideo
                                              ? Icons.play_circle_outline_rounded
                                              : isImage
                                                  ? Icons.image_outlined
                                                  : Icons.description_outlined,
                                      color: AppColors.confidenceBlue,
                                      size: 21.sp,
                                    ),
                                  ),
                                  SizedBox(width: 12.w),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'LESSON ${index + 1}',
                                          style: TextStyle(
                                            fontSize: 10.sp,
                                            fontWeight: FontWeight.w700,
                                            color: TruAgainUI.textSecondary,
                                            letterSpacing: 0.7,
                                          ),
                                        ),
                                        SizedBox(height: 2.h),
                                        Text(
                                          file.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 14.sp,
                                            fontWeight: FontWeight.w700,
                                            color: TruAgainUI.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: TruAgainUI.hint,
                                    size: 22.sp,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      )
                    : SingleChildScrollView(
                        padding: EdgeInsets.all(16.w),
                        child: Column(
                          children: [
                            Container(
                              width: double.infinity,
                              padding: EdgeInsets.all(12.w),
                              decoration: TruAgainUI.cardDecoration(),
                              child: checkFileType(_selectedFileUrl!) == "isPdf"
                                  ? SizedBox(
                                      height: 0.58.sh,
                                      child: SfPdfViewer.network(
                                        _selectedFileUrl!,
                                        controller: _pdfViewerController,
                                      ),
                                    )
                                  : checkFileType(_selectedFileUrl!) ==
                                          "isVideo"
                                      ? _buildVideoPlayer()
                                      : checkFileType(_selectedFileUrl!) ==
                                              "isImage"
                                          ? TruAgainNetworkImage(
                                              imageUrl: _selectedFileUrl!,
                                              fit: BoxFit.contain,
                                              borderRadius:
                                                  BorderRadius.circular(10.r),
                                              errorWidget: const Text(
                                                'Failed to load image',
                                              ),
                                            )
                                          : const Center(
                                              child: Text(
                                                'Unsupported file type',
                                              ),
                                            ),
                            ),
                            SizedBox(height: 16.h),
                            TruAgainSecondaryButton(
                              label: 'Back to Lessons List',
                              icon: Icons.arrow_back_rounded,
                              onPressed: _handleVideoBack,
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    ),
    );
  }
}
