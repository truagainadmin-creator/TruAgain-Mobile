import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as path;
import 'package:truagain/admin/widgets/admin_ui_components.dart';
import 'package:truagain/auditorium/course_videos.dart';
import 'package:truagain/auditorium/model/course_model.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/tru_again_network_image.dart';
import 'package:truagain/common/tru_again_ui.dart';

class EditCourseScreen extends StatefulWidget {
  const EditCourseScreen({super.key});

  @override
  State<EditCourseScreen> createState() => _EditCourseScreenState();
}

class _EditCourseScreenState extends State<EditCourseScreen> {
  final TextEditingController titleController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();

  List<CourseFileEdit> courseFiles = [];
  PlatformFile? selectedThumbnail;
  double thumbnailProgress = 0.0;
  bool isUpdating = false;
  bool hasNewThumbnail = false;
  bool _areLessonsReady = false;
  int _savedLessonCount = 0;

  late CourseModel course;

  final FirebaseStorage storage = FirebaseStorage.instance;

  @override
  void initState() {
    super.initState();
    course = Get.arguments as CourseModel;

    titleController.text = course.title;
    descriptionController.text = course.description;
    titleController.addListener(_onFieldChanged);
    descriptionController.addListener(_onFieldChanged);

    _loadLessons();
  }

  /// The course list has only the lesson names, so the video links are loaded
  /// here. Saving stays off until they are in place.
  Future<void> _loadLessons() async {
    try {
      final lessons = await loadCourseVideos(course);
      if (!mounted) return;
      setState(() {
        _savedLessonCount = lessons.length;
        courseFiles = [
          for (final lesson in lessons)
            CourseFileEdit(
              id: UniqueKey().toString(),
              originalTitle: lesson.title,
              originalUrl: lesson.url,
              titleController: TextEditingController(text: lesson.title)
                ..addListener(_onFieldChanged),
              file: null,
              hasNewFile: false,
              progress: 0.0,
            ),
        ];
        _areLessonsReady = true;
      });
    } catch (_) {
      if (!mounted) return;
      Navigator.of(context).pop();
      showAdminSnack(context, 'We could not load the lessons. Please try again.',
          isError: true);
    }
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  bool get _hasChanges {
    if (!_areLessonsReady) return false;
    if (hasNewThumbnail ||
        titleController.text.trim() != course.title.trim() ||
        descriptionController.text.trim() != course.description.trim() ||
        courseFiles.length != _savedLessonCount) {
      return true;
    }
    for (final file in courseFiles) {
      if (file.hasNewFile ||
          file.titleController.text.trim() != file.originalTitle.trim()) {
        return true;
      }
    }
    return false;
  }

  @override
  void dispose() {
    titleController.removeListener(_onFieldChanged);
    descriptionController.removeListener(_onFieldChanged);
    titleController.dispose();
    descriptionController.dispose();
    for (final f in courseFiles) {
      f.titleController.removeListener(_onFieldChanged);
      f.titleController.dispose();
    }
    super.dispose();
  }

  Future<void> _pickThumbnail() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result != null && result.files.isNotEmpty) {
      setState(() {
        selectedThumbnail = result.files.first;
        hasNewThumbnail = true;
        thumbnailProgress = 0.0;
      });
    }
  }

  Future<void> _addNewFile() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.video);
    if (result != null && result.files.isNotEmpty) {
      setState(() {
        courseFiles.add(
          CourseFileEdit(
            id: UniqueKey().toString(),
            originalTitle: '',
            originalUrl: '',
            titleController: TextEditingController()
              ..addListener(_onFieldChanged),
            file: result.files.first,
            hasNewFile: true,
            progress: 0.0,
          ),
        );
      });
    }
  }

  void _removeFile(int index) {
    setState(() {
      courseFiles[index].titleController.dispose();
      courseFiles.removeAt(index);
    });
  }

  Future<void> _updateCourse() async {
    if (titleController.text.trim().isEmpty ||
        descriptionController.text.trim().isEmpty) {
      showAdminSnack(
        context,
        'Please fill in course title and description.',
        isError: true,
      );
      return;
    }

    for (final courseFile in courseFiles) {
      if (courseFile.titleController.text.trim().isEmpty) {
        showAdminSnack(
          context,
          'Please provide a title for all lessons.',
          isError: true,
        );
        return;
      }
    }

    setState(() => isUpdating = true);

    try {
      final Map<String, dynamic> updatedData = {
        'title': titleController.text.trim(),
        'description': descriptionController.text.trim(),
      };

      if (hasNewThumbnail && selectedThumbnail != null) {
        final String thumbnailName =
            'thumb_${path.basename(selectedThumbnail!.path!)}';
        final File thumbnail = File(selectedThumbnail!.path!);

        final UploadTask thumbnailUploadTask = storage
            .ref('courses/${titleController.text.trim()}/$thumbnailName')
            .putFile(thumbnail);

        thumbnailUploadTask.snapshotEvents.listen((event) {
          if (event.totalBytes > 0 && mounted) {
            setState(() {
              thumbnailProgress =
                  (event.bytesTransferred / event.totalBytes) * 100;
            });
          }
        });

        final TaskSnapshot thumbnailSnapshot = await thumbnailUploadTask;
        updatedData['thumbnailURL'] =
            await thumbnailSnapshot.ref.getDownloadURL();
      }

      final List<CourseFile> updatedFiles = [];

      for (final courseFile in courseFiles) {
        if (courseFile.hasNewFile && courseFile.file != null) {
          final String fileName = path.basename(courseFile.file!.path!);
          final File videoFile = File(courseFile.file!.path!);

          final UploadTask uploadTask = storage
              .ref('courses/${titleController.text.trim()}/$fileName')
              .putFile(videoFile);

          int lastReportedProgress = 0;
          uploadTask.snapshotEvents.listen((event) {
            if (event.totalBytes > 0 && mounted) {
              final int currentProgress =
                  ((event.bytesTransferred / event.totalBytes) * 100).round();
              if (currentProgress >= lastReportedProgress + 10) {
                setState(() {
                  courseFile.progress = currentProgress.toDouble();
                  lastReportedProgress = currentProgress;
                });
              }
            }
          });

          final TaskSnapshot taskSnapshot = await uploadTask;
          final String fileUrl = await taskSnapshot.ref.getDownloadURL();

          updatedFiles.add(CourseFile(
            title: courseFile.titleController.text.trim(),
            url: fileUrl,
          ));
        } else {
          updatedFiles.add(CourseFile(
            title: courseFile.titleController.text.trim(),
            url: courseFile.originalUrl,
          ));
        }
      }

      await saveCourse(updatedData, updatedFiles, courseId: course.id);

      if (mounted) {
        Navigator.of(context).pop();
        showAdminSnack(
          context,
          'Course updated successfully!',
          isSuccess: true,
        );
      }
    } catch (e) {
      if (mounted) {
        showAdminSnack(context, 'Error updating course: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminDesign.pageBg,
      appBar: const TruAgainAppBar(
        title: 'Edit Course',
        showBottomDivider: true,
      ),
      body: Column(
        children: [
          TruAgainAdminHeroBanner(
            eyebrowIcon: Icons.videocam_outlined,
            eyebrowText: 'TruAgain Courses',
            title: 'Edit Course',
            subtitle: course.title,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(16.w),
                    decoration: AdminDesign.cardDecoration(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AdminFieldLabel('Course Title'),
                        TextField(
                          controller: titleController,
                          decoration: TruAgainUI.inputDecoration(
                            hintText: 'Course title',
                          ),
                        ),
                        SizedBox(height: 14.h),
                        const AdminFieldLabel('Description'),
                        TextField(
                          controller: descriptionController,
                          maxLines: 4,
                          decoration: TruAgainUI.inputDecoration(
                            hintText: 'Course description',
                          ),
                        ),
                        SizedBox(height: 16.h),
                        const AdminFieldLabel('Course Thumbnail'),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12.r),
                          child: hasNewThumbnail &&
                                  selectedThumbnail?.path != null
                              ? Image.file(
                                  File(selectedThumbnail!.path!),
                                  height: 165.h,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                )
                              : TruAgainNetworkImage(
                                  imageUrl: course.thumbnailURL,
                                  height: 165.h,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  backgroundColor: AdminDesign.mutedSurface,
                                ),
                        ),
                        SizedBox(height: 10.h),
                        SizedBox(
                          width: double.infinity,
                          height: 42.h,
                          child: OutlinedButton.icon(
                            onPressed: _pickThumbnail,
                            icon: Icon(
                              Icons.upload_rounded,
                              size: 17.sp,
                              color: AdminDesign.blue,
                            ),
                            label: Text(
                              'Choose New Thumbnail',
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w600,
                                color: AdminDesign.blue,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              side: const BorderSide(
                                color: AdminDesign.cardBorder,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10.r),
                              ),
                            ),
                          ),
                        ),
                        if (hasNewThumbnail && thumbnailProgress > 0) ...[
                          SizedBox(height: 8.h),
                          LinearProgressIndicator(
                            value: (thumbnailProgress / 100).clamp(0, 1),
                            minHeight: 6.h,
                            backgroundColor: AdminDesign.mutedSurface,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AdminDesign.blue,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      AdminFieldLabel(
                        'Course Lessons (${courseFiles.length})',
                      ),
                      OutlinedButton.icon(
                        onPressed: _addNewFile,
                        icon: Icon(
                          Icons.add_rounded,
                          size: 16.sp,
                          color: AdminDesign.blue,
                        ),
                        label: Text(
                          'Add New Video',
                          style: TextStyle(
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w600,
                            color: AdminDesign.blue,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: AdminDesign.cardBorder),
                          minimumSize: Size.zero,
                          padding: EdgeInsets.symmetric(
                            horizontal: 12.w,
                            vertical: 7.h,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  ...List.generate(courseFiles.length, (index) {
                    final file = courseFiles[index];
                    return Container(
                      margin: EdgeInsets.only(bottom: 12.h),
                      padding: EdgeInsets.all(14.w),
                      decoration: AdminDesign.cardDecoration(radius: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              AdminFieldLabel('Lesson ${index + 1}'),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _removeFile(index),
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18.sp,
                                  color: AdminDesign.mutedText,
                                ),
                              ),
                            ],
                          ),
                          TextField(
                            controller: file.titleController,
                            decoration: TruAgainUI.inputDecoration(
                              hintText: 'Lesson title',
                            ),
                          ),
                          SizedBox(height: 10.h),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 12.w,
                              vertical: 8.h,
                            ),
                            decoration: BoxDecoration(
                              color: AdminDesign.pageBg,
                              borderRadius: BorderRadius.circular(10.r),
                              border:
                                  Border.all(color: AdminDesign.cardBorder),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.video_file_outlined,
                                  size: 18.sp,
                                  color: AdminDesign.blue,
                                ),
                                SizedBox(width: 8.w),
                                Expanded(
                                  child: Text(
                                    file.hasNewFile && file.file != null
                                        ? file.file!.name
                                        : file.originalTitle.isNotEmpty
                                            ? file.originalTitle
                                            : 'Lesson ${index + 1}.mp4',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5.sp,
                                      fontWeight: FontWeight.w500,
                                      color: AdminDesign.navy,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    final result =
                                        await FilePicker.platform.pickFiles(
                                      type: FileType.video,
                                    );
                                    if (result != null &&
                                        result.files.isNotEmpty) {
                                      setState(() {
                                        courseFiles[index].file =
                                            result.files.first;
                                        courseFiles[index].hasNewFile = true;
                                        courseFiles[index].progress = 0.0;
                                      });
                                    }
                                  },
                                  style: TextButton.styleFrom(
                                    foregroundColor: AdminDesign.blue,
                                    minimumSize: Size.zero,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 8.w,
                                      vertical: 4.h,
                                    ),
                                    textStyle: TextStyle(
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  child: const Text('Replace Video'),
                                ),
                              ],
                            ),
                          ),
                          if (file.hasNewFile && file.progress > 0) ...[
                            SizedBox(height: 8.h),
                            LinearProgressIndicator(
                              value: (file.progress / 100).clamp(0, 1),
                              minHeight: 6.h,
                              backgroundColor: AdminDesign.mutedSurface,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                AdminDesign.blue,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AdminDesign.cardBorder)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 46.h,
                      child: OutlinedButton(
                        onPressed:
                            isUpdating ? null : () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AdminDesign.navy,
                          side:
                              const BorderSide(color: AdminDesign.cardBorder),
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
                    flex: 2,
                    child: SizedBox(
                      height: 46.h,
                      child: ElevatedButton(
                        onPressed: (isUpdating || !_hasChanges)
                            ? null
                            : _updateCourse,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AdminDesign.blue,
                          disabledBackgroundColor: const Color(0xFFE5E7EB),
                          foregroundColor: Colors.white,
                          disabledForegroundColor: const Color(0xFF9CA3AF),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                        ),
                        child: isUpdating
                            ? CustomLoadingIndicator(
                                size: 22.w,
                                color: Colors.white,
                              )
                            : Text(
                                'Update Course',
                                style: TextStyle(
                                  fontSize: 14.5.sp,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CourseFileEdit {
  final String id;
  final String originalTitle;
  final String originalUrl;
  final TextEditingController titleController;
  PlatformFile? file;
  bool hasNewFile;
  double progress;

  CourseFileEdit({
    required this.id,
    required this.originalTitle,
    required this.originalUrl,
    required this.titleController,
    required this.file,
    required this.hasNewFile,
    required this.progress,
  });
}
