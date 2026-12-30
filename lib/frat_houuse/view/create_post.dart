// lib/screens/create_post.dart
import 'dart:developer';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:truagain/common/subscription_required_dialog.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../auth/model/User_model.dart';
import '../../common/tru_again_ui.dart';
import '../../constants/colors.dart';
import '../controller/frat_house_controller.dart';

class CreatePost extends StatefulWidget {
  const CreatePost({super.key});

  @override
  State<CreatePost> createState() => _CreatePostState();
}

class _CreatePostState extends State<CreatePost> {
  final PostsContoller firebaseController = Get.find<PostsContoller>();
  final TextEditingController _postController = TextEditingController();
  String dropdownValue = 'Anyone';
  final FirebaseAuth _auth = FirebaseAuth.instance;
  String avatar = '';
  String name = '';
  bool _isTextEmpty = true;
  List<PlatformFile> _selectedMediaFiles = [];
  bool _isUploading = false;

  void getUserById() async {
    log('in get user');
    try {
      UserModel? user =
          await firebaseController.getUserById(_auth.currentUser!.uid);
      // log(user!.email);
      // log(user.userAvatar);
      if (user!.userAvatar.isNotEmpty) {
        setState(() {
          avatar = user.userAvatar;
          name = user.name;
        });
        // log('avatar ' + avatar);
      } else {
        setState(() {
          avatar = firebaseController.currentUser.value!.userAvatar;
          name = firebaseController.currentUser.value!.email;
        });
      }
    } catch (e) {
      log(e.toString());
    }
  }

  // Method to pick media files
  Future<void> _pickMediaFiles() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: true,
        allowedExtensions: null,
      );

      if (result != null && result.files.isNotEmpty) {
        setState(() {
          _selectedMediaFiles.addAll(result.files);
        });
        if (mounted) {
          showTruAgainSnack(
            context,
            'Selected ${result.files.length} file(s). Total: ${_selectedMediaFiles.length}',
            isSuccess: true,
          );
        }
      }
    } catch (e) {
      log('Failed to select files: $e');
      if (mounted) {
        showTruAgainSnack(
          context,
          'Failed to select files. Please try again.',
          isError: true,
        );
      }
    }
  }

  // Method to capture photo from camera
  Future<void> _capturePhoto() async {
    try {
      final XFile? photo = await ImagePicker().pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );

      if (photo != null) {
        File file = File(photo.path);
        PlatformFile platformFile = PlatformFile(
          name: photo.name,
          path: photo.path,
          size: await file.length(),
          bytes: await file.readAsBytes(),
        );

        setState(() {
          _selectedMediaFiles.add(platformFile);
        });
        if (mounted) {
          showTruAgainSnack(
            context,
            'Photo captured successfully!',
            isSuccess: true,
          );
        }
      }
    } catch (e) {
      log('Failed to capture photo: $e');
      if (mounted) {
        showTruAgainSnack(
          context,
          'Failed to capture photo. Please try again.',
          isError: true,
        );
      }
    }
  }

  // Method to capture video from camera
  Future<void> _captureVideo() async {
    try {
      final XFile? video = await ImagePicker().pickVideo(
        source: ImageSource.camera,
        maxDuration: const Duration(minutes: 5),
      );

      if (video != null) {
        File file = File(video.path);
        PlatformFile platformFile = PlatformFile(
          name: video.name,
          path: video.path,
          size: await file.length(),
          bytes: await file.readAsBytes(),
        );

        setState(() {
          _selectedMediaFiles.add(platformFile);
        });
        if (mounted) {
          showTruAgainSnack(
            context,
            'Video captured successfully!',
            isSuccess: true,
          );
        }
      }
    } catch (e) {
      log('Failed to capture video: $e');
      if (mounted) {
        showTruAgainSnack(
          context,
          'Failed to capture video. Please try again.',
          isError: true,
        );
      }
    }
  }

  // Method to show photo source options (Camera vs Gallery)
  void _showPhotoSourceOptions() {
    showTruAgainActionSheet(
      context: context,
      eyebrowIcon: Icons.photo_camera_outlined,
      eyebrowText: 'MEDIA ATTACHMENT',
      title: 'Select Photo Source',
      subtitle: 'Choose where to attach your photo from.',
      options: [
        TruAgainSheetOption(
          icon: Icons.camera_alt_outlined,
          title: 'Take Photo',
          subtitle: 'Capture a new photo with your camera',
          onTap: () {
            Navigator.pop(context);
            _capturePhoto();
          },
        ),
        TruAgainSheetOption(
          icon: Icons.photo_library_outlined,
          title: 'Choose from Gallery',
          subtitle: 'Select one or more photos from your library',
          iconColor: TruAgainUI.successText,
          iconBg: TruAgainUI.successBg,
          onTap: () {
            Navigator.pop(context);
            _pickPhotosFromGallery();
          },
        ),
      ],
    );
  }

  // Method to show video source options (Camera vs Gallery)
  void _showVideoSourceOptions() {
    showTruAgainActionSheet(
      context: context,
      eyebrowIcon: Icons.videocam_outlined,
      eyebrowText: 'MEDIA ATTACHMENT',
      title: 'Select Video Source',
      subtitle: 'Choose where to attach your video from.',
      options: [
        TruAgainSheetOption(
          icon: Icons.videocam_outlined,
          title: 'Record Video',
          subtitle: 'Record a new video with your camera',
          iconColor: TruAgainUI.goldText,
          iconBg: TruAgainUI.goldBg,
          onTap: () {
            Navigator.pop(context);
            _captureVideo();
          },
        ),
        TruAgainSheetOption(
          icon: Icons.video_library_outlined,
          title: 'Choose from Gallery',
          subtitle: 'Select an existing video from your library',
          onTap: () {
            Navigator.pop(context);
            _pickVideosFromGallery();
          },
        ),
      ],
    );
  }

  // Method to pick photos from gallery
  Future<void> _pickPhotosFromGallery() async {
    try {
      final List<XFile> photos = await ImagePicker().pickMultipleMedia();

      if (photos.isNotEmpty) {
        for (XFile photo in photos) {
          File file = File(photo.path);
          PlatformFile platformFile = PlatformFile(
            name: photo.name,
            path: photo.path,
            size: await file.length(),
            bytes: await file.readAsBytes(),
          );
          
          setState(() {
            _selectedMediaFiles.add(platformFile);
          });
        }
        if (mounted) {
          showTruAgainSnack(
            context,
            'Selected ${photos.length} media file(s)',
            isSuccess: true,
          );
        }
      }
    } catch (e) {
      log('Failed to select photos: $e');
      if (mounted) {
        showTruAgainSnack(
          context,
          'Failed to select photos. Please try again.',
          isError: true,
        );
      }
    }
  }

  // Method to pick videos from gallery
  Future<void> _pickVideosFromGallery() async {
    try {
      final XFile? video = await ImagePicker().pickVideo(
        source: ImageSource.gallery,
      );

      if (video != null) {
        File file = File(video.path);
        PlatformFile platformFile = PlatformFile(
          name: video.name,
          path: video.path,
          size: await file.length(),
          bytes: await file.readAsBytes(),
        );

        setState(() {
          _selectedMediaFiles.add(platformFile);
        });
        if (mounted) {
          showTruAgainSnack(
            context,
            'Video selected successfully!',
            isSuccess: true,
          );
        }
      }
    } catch (e) {
      log('Failed to select video: $e');
      if (mounted) {
        showTruAgainSnack(
          context,
          'Failed to select video. Please try again.',
          isError: true,
        );
      }
    }
  }

  // Method to remove a selected media file
  void _removeMediaFile(int index) {
    setState(() {
      _selectedMediaFiles.removeAt(index);
    });
  }

  // Method to get media type icon
  IconData _getMediaTypeIcon(PlatformFile file) {
    String extension = file.extension?.toLowerCase() ?? '';
    
    if (['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'].contains(extension)) {
      return Icons.image;
    } else if (['mp4', 'mov', 'avi', 'mkv', 'wmv'].contains(extension)) {
      return Icons.video_library;
    } else {
      return Icons.description;
    }
  }

  @override
  void initState() {
    super.initState();
    getUserById();
    _postController.addListener(_updateButtonColor);
  }

  @override
  void dispose() {
    _postController.removeListener(_updateButtonColor);
    _postController.dispose();
    super.dispose();
  }

  void _updateButtonColor() {
    setState(() {
      _isTextEmpty = _postController.text.trim().isEmpty;
    });
  }

  @override
  Widget build(BuildContext context) {
    log(avatar);
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: TruAgainAppBar(
        title: 'Create Post',
        backgroundColor: Colors.white,
        actions: [
          Padding(
            padding: EdgeInsets.fromLTRB(8.w, 8.h, 16.w, 8.h),
            child: ElevatedButton(
              onPressed: _isUploading
                  ? null
                  : () async {
                      final user = firebaseController.currentUser.value;
                      final bool canPost = user != null &&
                          ((user.isSubscribed && user.isSubscribedWithCourses) ||
                              user.hasFreeTrial == true);
                      if (canPost) {
                        String content = _postController.text.trim();
                        if (content.isNotEmpty ||
                            _selectedMediaFiles.isNotEmpty) {
                          setState(() {
                            _isUploading = true;
                          });

                          try {
                            await firebaseController.createPost(
                              content,
                              avatar,
                              mediaFiles: _selectedMediaFiles.isNotEmpty
                                  ? _selectedMediaFiles
                                  : null,
                            );
                          } finally {
                            if (mounted) {
                              setState(() {
                                _isUploading = false;
                              });
                            }
                          }
                        } else {
                          showTruAgainSnack(
                            context,
                            'Post cannot be empty and must have content or media.',
                            isError: true,
                          );
                        }
                      } else {
                        showSubscriptionRequiredDialog(context);
                      }
                    },
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor:
                    (_isTextEmpty && _selectedMediaFiles.isEmpty) ||
                            _isUploading
                        ? TruAgainUI.border
                        : AppColors.primaryButtonColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
              child: Text(
                _isUploading ? 'Uploading...' : 'Post',
                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w700),
              ),
            ),
          )
        ],
      ),
      body: Padding(
        padding: EdgeInsets.all(16.w),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.all(16.w),
          decoration: TruAgainUI.cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Obx(() {
                    final user = firebaseController.currentUser.value;
                    final avatarUrl = user?.userAvatar ?? '';
                    return CircleAvatar(
                      radius: 22.r,
                      backgroundColor: TruAgainUI.blueBg,
                      backgroundImage: avatarUrl.isNotEmpty &&
                              !avatarUrl.contains('via.placeholder.com')
                          ? NetworkImage(avatarUrl)
                          : null,
                      child: avatarUrl.isEmpty ||
                              avatarUrl.contains('via.placeholder.com')
                          ? Text(
                              name.isNotEmpty ? name[0].toUpperCase() : 'U',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryButtonColor,
                              ),
                            )
                          : null,
                    );
                  }),
                  SizedBox(width: 12.w),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isNotEmpty ? name : 'TruAgain Member',
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w700,
                          color: TruAgainUI.textPrimary,
                        ),
                      ),
                      Text(
                        'Sharing with Frat House',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: TruAgainUI.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              SizedBox(height: 16.h),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _ComposerChipButton(
                      icon: Icons.camera_alt_outlined,
                      label: 'Camera',
                      color: AppColors.primaryButtonColor,
                      onTap: _capturePhoto,
                    ),
                    SizedBox(width: 8.w),
                    _ComposerChipButton(
                      icon: Icons.photo_library_outlined,
                      label: 'Photos',
                      color: TruAgainUI.successText,
                      onTap: _showPhotoSourceOptions,
                    ),
                    SizedBox(width: 8.w),
                    _ComposerChipButton(
                      icon: Icons.videocam_outlined,
                      label: 'Videos',
                      color: TruAgainUI.goldText,
                      onTap: _showVideoSourceOptions,
                    ),
                  ],
                ),
              ),
              if (_selectedMediaFiles.isNotEmpty) ...[
                SizedBox(height: 12.h),
                SizedBox(
                  height: 112.h,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _selectedMediaFiles.length,
                    itemBuilder: (context, index) {
                      PlatformFile file = _selectedMediaFiles[index];
                      return Container(
                        width: 100.w,
                        margin: EdgeInsets.only(right: 10.w),
                        decoration: BoxDecoration(
                          color: TruAgainUI.surfaceSoft,
                          border: Border.all(color: TruAgainUI.border),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: Stack(
                          children: [
                            Container(
                              width: double.infinity,
                              height: double.infinity,
                              padding: EdgeInsets.all(8.w),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    _getMediaTypeIcon(file),
                                    size: 36.sp,
                                    color: AppColors.primaryButtonColor,
                                  ),
                                  SizedBox(height: 6.h),
                                  Text(
                                    file.name,
                                    style: TextStyle(
                                      fontSize: 10.sp,
                                      color: TruAgainUI.textPrimary,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: GestureDetector(
                                onTap: () => _removeMediaFile(index),
                                child: Container(
                                  padding: EdgeInsets.all(3.w),
                                  decoration: BoxDecoration(
                                    color: TruAgainUI.danger,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 12.sp,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
              SizedBox(height: 14.h),
              Divider(height: 1, color: TruAgainUI.border),
              SizedBox(height: 8.h),
              Expanded(
                child: TextField(
                  controller: _postController,
                  maxLines: null,
                  style: TextStyle(
                    fontSize: 16.sp,
                    color: TruAgainUI.textPrimary,
                    height: 1.45,
                  ),
                  decoration: InputDecoration(
                    hintText:
                        'Share a win, tip, or question with the community...',
                    border: InputBorder.none,
                    hintStyle: TextStyle(
                      fontSize: 16.sp,
                      color: TruAgainUI.hint,
                    ),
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

class _ComposerChipButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ComposerChipButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17.sp, color: color),
            SizedBox(width: 6.w),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5.sp,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
