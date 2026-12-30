import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:path/path.dart' as path;
import 'package:truagain/admin/widgets/admin_ui_components.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/tru_again_ui.dart';

class UploadCourseScreen extends StatefulWidget {
  const UploadCourseScreen({super.key});

  @override
  State<UploadCourseScreen> createState() => _UploadCourseScreenState();
}

class _UploadCourseScreenState extends State<UploadCourseScreen> {
  List<UploadFile> selectedFiles = [];
  PlatformFile? selectedThumbnail;
  double thumbnailProgress = 0.0;
  bool isUploading = false;

  final FirebaseStorage storage = FirebaseStorage.instance;
  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  final TextEditingController titleController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    for (final f in selectedFiles) {
      f.titleController.dispose();
    }
    super.dispose();
  }

  Future<void> _addNewFile() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.video);
    if (result != null && result.files.isNotEmpty) {
      setState(() {
        selectedFiles.add(
          UploadFile(
            file: result.files.first,
            titleController: TextEditingController(),
            progress: 0.0,
          ),
        );
      });
    }
  }

  Future<void> _pickThumbnail() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result != null && result.files.isNotEmpty) {
      setState(() {
        selectedThumbnail = result.files.first;
        thumbnailProgress = 0.0;
      });
    }
  }

  Future<void> _uploadFiles() async {
    if (titleController.text.trim().isEmpty) {
      showAdminSnack(context, 'Please enter a course title.', isError: true);
      return;
    }
    if (selectedThumbnail == null || selectedFiles.isEmpty) {
      showAdminSnack(
        context,
        'Please select a course thumbnail and at least one lesson video.',
        isError: true,
      );
      return;
    }

    setState(() => isUploading = true);

    try {
      final String thumbnailName =
          'thumb_${path.basename(selectedThumbnail!.path!)}';
      final File thumbnail = File(selectedThumbnail!.path!);

      final UploadTask thumbnailUploadTask = storage
          .ref('courses/${titleController.text.trim()}/$thumbnailName')
          .putFile(thumbnail);

      int lastThumbnailProgress = 0;
      thumbnailUploadTask.snapshotEvents.listen((event) {
        if (event.totalBytes > 0 && mounted) {
          final int currentProgress =
              ((event.bytesTransferred / event.totalBytes) * 100).round();
          if (currentProgress >= lastThumbnailProgress + 10) {
            setState(() {
              thumbnailProgress = currentProgress.toDouble();
              lastThumbnailProgress = currentProgress;
            });
          }
        }
      });

      final TaskSnapshot thumbnailSnapshot = await thumbnailUploadTask;
      final String uploadedThumbnailUrl =
          await thumbnailSnapshot.ref.getDownloadURL();

      final List<Map<String, String>> uploadedFiles = [];

      for (final file in selectedFiles) {
        final String fileName = path.basename(file.file.path!);
        final File videoFile = File(file.file.path!);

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
                file.progress = currentProgress.toDouble();
                lastReportedProgress = currentProgress;
              });
            }
          }
        });

        final TaskSnapshot taskSnapshot = await uploadTask;
        final String fileUrl = await taskSnapshot.ref.getDownloadURL();

        uploadedFiles.add({
          'url': fileUrl,
          'title': file.titleController.text.trim().isNotEmpty
              ? file.titleController.text.trim()
              : file.file.name,
        });
      }

      await firestore.collection('courses').add({
        'title': titleController.text.trim(),
        'description': descriptionController.text.trim(),
        'files': uploadedFiles,
        'thumbnailURL': uploadedThumbnailUrl,
        'isPurchased': false,
      });

      if (mounted) {
        Navigator.of(context).pop();
        showAdminSnack(
          context,
          'Course uploaded successfully!',
          isSuccess: true,
        );
      }
    } catch (e) {
      if (mounted) {
        showAdminSnack(context, 'Error uploading course: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminDesign.pageBg,
      appBar: const TruAgainAppBar(
        title: 'Upload Course',
        showBottomDivider: true,
      ),
      body: Column(
        children: [
          const TruAgainAdminHeroBanner(
            eyebrowIcon: Icons.videocam_outlined,
            eyebrowText: 'TruAgain Courses',
            title: 'Upload Course',
            subtitle:
                'Publish a new video course and sequential lessons to The Auditorium.',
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
                            hintText: 'Enter course title',
                          ),
                        ),
                        SizedBox(height: 14.h),
                        const AdminFieldLabel('Description'),
                        TextField(
                          controller: descriptionController,
                          maxLines: 4,
                          decoration: TruAgainUI.inputDecoration(
                            hintText: 'Enter course description',
                          ),
                        ),
                        SizedBox(height: 16.h),
                        const AdminFieldLabel('Course Thumbnail'),
                        TruAgainUploadBox(
                          icon: Icons.upload_rounded,
                          title: 'Click to upload thumbnail',
                          subtitle: 'PNG, JPG or WEBP',
                          selectedFileName: selectedThumbnail?.name,
                          progress: thumbnailProgress,
                          onTap: _pickThumbnail,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      AdminFieldLabel(
                        'Course Lessons (${selectedFiles.length})',
                      ),
                      OutlinedButton.icon(
                        onPressed: _addNewFile,
                        icon: Icon(
                          Icons.add_rounded,
                          size: 16.sp,
                          color: AdminDesign.blue,
                        ),
                        label: Text(
                          'Add Video',
                          style: TextStyle(
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w600,
                            color: AdminDesign.blue,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: AdminDesign.blue),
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
                  if (selectedFiles.isEmpty)
                    InkWell(
                      onTap: _addNewFile,
                      borderRadius: BorderRadius.circular(14.r),
                      child: const TruAgainAdminEmptyState(
                        icon: Icons.movie_creation_outlined,
                        title: 'No videos added yet',
                        subtitle:
                            'Tap to upload the first video lesson for this course.',
                      ),
                    )
                  else
                    ...List.generate(selectedFiles.length, (index) {
                      final lesson = selectedFiles[index];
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
                                  onPressed: () {
                                    setState(() {
                                      selectedFiles[index]
                                          .titleController
                                          .dispose();
                                      selectedFiles.removeAt(index);
                                    });
                                  },
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18.sp,
                                    color: AdminDesign.mutedText,
                                  ),
                                ),
                              ],
                            ),
                            TextField(
                              controller: lesson.titleController,
                              decoration: TruAgainUI.inputDecoration(
                                hintText: 'Enter lesson title',
                              ),
                            ),
                            SizedBox(height: 10.h),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 12.w,
                                vertical: 10.h,
                              ),
                              decoration: BoxDecoration(
                                color: AdminDesign.pageBg,
                                borderRadius: BorderRadius.circular(10.r),
                                border: Border.all(
                                  color: AdminDesign.cardBorder,
                                ),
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
                                      lesson.file.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5.sp,
                                        fontWeight: FontWeight.w500,
                                        color: AdminDesign.navy,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (lesson.progress > 0) ...[
                              SizedBox(height: 8.h),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999.r),
                                child: LinearProgressIndicator(
                                  value: (lesson.progress / 100).clamp(0, 1),
                                  minHeight: 6.h,
                                  backgroundColor: AdminDesign.mutedSurface,
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                    AdminDesign.blue,
                                  ),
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
                            isUploading ? null : () => Navigator.pop(context),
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
                        onPressed: isUploading ? null : _uploadFiles,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AdminDesign.blue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                        ),
                        child: isUploading
                            ? CustomLoadingIndicator(
                                size: 22.w,
                                color: Colors.white,
                              )
                            : Text(
                                'Upload Course',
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

class UploadFile {
  PlatformFile file;
  TextEditingController titleController;
  double progress;

  UploadFile({
    required this.file,
    required this.titleController,
    required this.progress,
  });
}
