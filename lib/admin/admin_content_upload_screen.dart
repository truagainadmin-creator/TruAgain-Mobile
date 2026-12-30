import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as path;
import 'package:truagain/admin/admin_content_management_screen.dart';
import 'package:truagain/admin/upload_book_screen.dart';
import 'package:truagain/admin/upload_course_screen.dart';
import 'package:truagain/admin/view_all_users_screen.dart';
import 'package:truagain/admin/widgets/admin_ui_components.dart';

class AdminUploadContentScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;

  const AdminUploadContentScreen({
    super.key,
    this.onSelectTab,
  });

  @override
  State<AdminUploadContentScreen> createState() =>
      _AdminUploadContentScreenState();
}

class _AdminUploadContentScreenState extends State<AdminUploadContentScreen> {
  bool _isUploadingIntro = false;
  double _introProgress = 0.0;

  Future<void> _uploadIntroVideo() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.video);
      if (result == null || result.files.isEmpty) return;
      final filePath = result.files.first.path;
      if (filePath == null) return;

      setState(() {
        _isUploadingIntro = true;
        _introProgress = 0.0;
      });

      final file = File(filePath);
      final fileName =
          '${DateTime.now().millisecondsSinceEpoch}_${path.basename(filePath)}';
      final task = FirebaseStorage.instance
          .ref('intro-videos/$fileName')
          .putFile(file);

      task.snapshotEvents.listen((event) {
        if (event.totalBytes > 0 && mounted) {
          setState(() {
            _introProgress = event.bytesTransferred / event.totalBytes;
          });
        }
      });

      final snap = await task;
      final url = await snap.ref.getDownloadURL();
      await FirebaseFirestore.instance.collection('intro').add({
        'createdAt': Timestamp.now(),
        'uploadedBy': FirebaseAuth.instance.currentUser?.uid ?? '',
        'videoUrl': url,
      });

      if (mounted) {
        showAdminSnack(
          context,
          'Intro video uploaded successfully.',
          isSuccess: true,
        );
      }
    } catch (e) {
      if (mounted) {
        showAdminSnack(
          context,
          'Failed to upload intro video: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploadingIntro = false;
          _introProgress = 0.0;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminDesign.pageBg,
      appBar: const TruAgainAdminTopBar(),
      endDrawer: TruAgainAdminDrawer(
        activeTabIndex: 0,
        onSelectTab: widget.onSelectTab,
        onManageContent: () {
          Get.to(() => const AdminContentManagementScreen());
        },
        onViewAllUsers: () {
          Get.to(() => const ViewAllUsersScreen());
        },
      ),
      body: AdminLibraryView(
        topBanner: TruAgainAdminHeroBanner(
          eyebrowIcon: Icons.verified_user_outlined,
          eyebrowText: 'TruAgain Admin Console',
          title: 'Content & Library Hub',
          subtitle:
              'Upload intro videos, publish books and courses, and manage your library.',
          bottomContent: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _HeroActionButton(
                      icon: Icons.upload_rounded,
                      label: _isUploadingIntro
                          ? 'Uploading ${(_introProgress * 100).toInt()}%'
                          : 'Intro Video',
                      isSecondary: true,
                      onPressed: _isUploadingIntro ? null : _uploadIntroVideo,
                    ),
                  ),
                  SizedBox(width: 6.w),
                  Expanded(
                    child: _HeroActionButton(
                      icon: Icons.add_rounded,
                      label: 'Upload Book',
                      onPressed: () {
                        Get.to(() => const UploadBookScreen());
                      },
                    ),
                  ),
                  SizedBox(width: 6.w),
                  Expanded(
                    child: _HeroActionButton(
                      icon: Icons.add_rounded,
                      label: 'Upload Course',
                      onPressed: () {
                        Get.to(() => const UploadCourseScreen());
                      },
                    ),
                  ),
                ],
              ),
              if (_isUploadingIntro) ...[
                SizedBox(height: 10.h),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999.r),
                  child: LinearProgressIndicator(
                    value: _introProgress,
                    minHeight: 5.h,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(AdminDesign.gold),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSecondary;
  final VoidCallback? onPressed;

  const _HeroActionButton({
    required this.icon,
    required this.label,
    this.isSecondary = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final child = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14.sp, color: Colors.white),
          SizedBox(width: 4.w),
          Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );

    if (isSecondary) {
      return OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white.withValues(alpha: 0.10),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
          padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 8.h),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9.r),
          ),
        ),
        child: child,
      );
    }

    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AdminDesign.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 8.h),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9.r),
        ),
      ),
      child: child,
    );
  }
}
