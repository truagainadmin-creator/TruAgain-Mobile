import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as path;
import 'package:truagain/admin/widgets/admin_ui_components.dart';
import 'package:truagain/auditorium/model/book_model.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/pdf_viewer_screen.dart';
import 'package:truagain/common/tru_again_network_image.dart';
import 'package:truagain/common/tru_again_ui.dart';

class EditBookScreen extends StatefulWidget {
  const EditBookScreen({super.key});

  @override
  State<EditBookScreen> createState() => _EditBookScreenState();
}

class _EditBookScreenState extends State<EditBookScreen> {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController authorController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();

  PlatformFile? selectedFile;
  PlatformFile? selectedThumbnail;
  double uploadProgress = 0.0;
  double thumbnailProgress = 0.0;
  bool isUpdating = false;

  late Book book;
  bool hasNewFile = false;
  bool hasNewThumbnail = false;

  final FirebaseStorage storage = FirebaseStorage.instance;
  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
    book = Get.arguments as Book;
    nameController.text = book.name;
    authorController.text = book.author;
    descriptionController.text = book.description;
    nameController.addListener(_onFieldChanged);
    authorController.addListener(_onFieldChanged);
    descriptionController.addListener(_onFieldChanged);
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  bool get _hasChanges {
    return hasNewFile ||
        hasNewThumbnail ||
        nameController.text.trim() != book.name.trim() ||
        authorController.text.trim() != book.author.trim() ||
        descriptionController.text.trim() != book.description.trim();
  }

  @override
  void dispose() {
    nameController.removeListener(_onFieldChanged);
    authorController.removeListener(_onFieldChanged);
    descriptionController.removeListener(_onFieldChanged);
    nameController.dispose();
    authorController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (result != null && result.files.isNotEmpty) {
      setState(() {
        selectedFile = result.files.first;
        hasNewFile = true;
        uploadProgress = 0.0;
      });
    }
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

  Future<void> _updateBook() async {
    if (nameController.text.trim().isEmpty ||
        authorController.text.trim().isEmpty ||
        descriptionController.text.trim().isEmpty) {
      showAdminSnack(context, 'Please fill in all fields.', isError: true);
      return;
    }

    setState(() => isUpdating = true);

    try {
      final Map<String, dynamic> updatedData = {
        'name': nameController.text.trim(),
        'author': authorController.text.trim(),
        'description': descriptionController.text.trim(),
      };

      if (hasNewFile && selectedFile != null) {
        final String fileName = path.basename(selectedFile!.path!);
        final File file = File(selectedFile!.path!);

        final UploadTask uploadTask = storage
            .ref('books/${nameController.text.trim()}/$fileName')
            .putFile(file);

        uploadTask.snapshotEvents.listen((TaskSnapshot snapshot) {
          if (snapshot.totalBytes > 0 && mounted) {
            setState(() {
              uploadProgress =
                  (snapshot.bytesTransferred / snapshot.totalBytes) * 100;
            });
          }
        });

        final TaskSnapshot uploadTaskSnapshot = await uploadTask;
        updatedData['url'] = await uploadTaskSnapshot.ref.getDownloadURL();
      }

      if (hasNewThumbnail && selectedThumbnail != null) {
        final String thumbnailName =
            'thumb_${path.basename(selectedThumbnail!.path!)}';
        final File thumbnail = File(selectedThumbnail!.path!);

        final UploadTask thumbnailUploadTask = storage
            .ref('books/${nameController.text.trim()}/$thumbnailName')
            .putFile(thumbnail);

        thumbnailUploadTask.snapshotEvents.listen((TaskSnapshot snapshot) {
          if (snapshot.totalBytes > 0 && mounted) {
            setState(() {
              thumbnailProgress =
                  (snapshot.bytesTransferred / snapshot.totalBytes) * 100;
            });
          }
        });

        final TaskSnapshot thumbnailUploadTaskSnapshot =
            await thumbnailUploadTask;
        updatedData['image'] =
            await thumbnailUploadTaskSnapshot.ref.getDownloadURL();
      }

      await firestore.collection('books').doc(book.bookId).update(updatedData);

      if (mounted) {
        Navigator.of(context).pop();
        showAdminSnack(
          context,
          'Book updated successfully!',
          isSuccess: true,
        );
      }
    } catch (e) {
      if (mounted) {
        showAdminSnack(context, 'Error updating book: $e', isError: true);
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
        title: 'Edit Book',
        showBottomDivider: true,
      ),
      body: Column(
        children: [
          TruAgainAdminHeroBanner(
            eyebrowIcon: Icons.menu_book_outlined,
            eyebrowText: 'TruAgain Library',
            title: 'Edit Book',
            subtitle: book.name,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: EdgeInsets.all(16.w),
                    decoration: AdminDesign.cardDecoration(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AdminFieldLabel('Book Title'),
                        TextField(
                          controller: nameController,
                          decoration: TruAgainUI.inputDecoration(
                            hintText: 'Book title',
                          ),
                        ),
                        SizedBox(height: 14.h),
                        const AdminFieldLabel('Author'),
                        TextField(
                          controller: authorController,
                          decoration: TruAgainUI.inputDecoration(
                            hintText: 'Author name',
                          ),
                        ),
                        SizedBox(height: 14.h),
                        const AdminFieldLabel('Description'),
                        TextField(
                          controller: descriptionController,
                          maxLines: 5,
                          decoration: TruAgainUI.inputDecoration(
                            hintText: 'Book description',
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 14.h),
                  Container(
                    padding: EdgeInsets.all(16.w),
                    decoration: AdminDesign.cardDecoration(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AdminFieldLabel('Cover Image'),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12.r),
                          child: hasNewThumbnail &&
                                  selectedThumbnail?.path != null
                              ? Image.file(
                                  File(selectedThumbnail!.path!),
                                  height: 180.h,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                )
                              : TruAgainNetworkImage(
                                  imageUrl: book.image,
                                  height: 180.h,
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
                              'Choose New Cover',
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
                  SizedBox(height: 14.h),
                  Container(
                    padding: EdgeInsets.all(16.w),
                    decoration: AdminDesign.cardDecoration(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const AdminFieldLabel('Book PDF File'),
                            if (book.url.isNotEmpty)
                              TextButton(
                                onPressed: () {
                                  Get.to(() => PDFViewerScreen(
                                        pdfUrl: book.url,
                                        title: book.name,
                                      ));
                                },
                                style: TextButton.styleFrom(
                                  foregroundColor: AdminDesign.blue,
                                  minimumSize: Size.zero,
                                  padding: EdgeInsets.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  textStyle: TextStyle(
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                child: const Text('Preview PDF'),
                              ),
                          ],
                        ),
                        Container(
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: AdminDesign.pageBg,
                            borderRadius: BorderRadius.circular(10.r),
                            border: Border.all(color: AdminDesign.cardBorder),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38.w,
                                height: 38.w,
                                decoration: BoxDecoration(
                                  color: AdminDesign.blueBg,
                                  borderRadius: BorderRadius.circular(9.r),
                                ),
                                child: Icon(
                                  Icons.picture_as_pdf_outlined,
                                  color: AdminDesign.blue,
                                  size: 20.sp,
                                ),
                              ),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      hasNewFile && selectedFile != null
                                          ? selectedFile!.name
                                          : 'Current PDF attached',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.sp,
                                        fontWeight: FontWeight.w600,
                                        color: AdminDesign.navy,
                                      ),
                                    ),
                                    SizedBox(height: 2.h),
                                    Text(
                                      'Upload a replacement PDF if needed',
                                      style: TextStyle(
                                        fontSize: 11.5.sp,
                                        color: AdminDesign.mutedText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 10.h),
                        SizedBox(
                          width: double.infinity,
                          height: 42.h,
                          child: OutlinedButton.icon(
                            onPressed: _pickFile,
                            icon: Icon(
                              Icons.upload_rounded,
                              size: 17.sp,
                              color: AdminDesign.blue,
                            ),
                            label: Text(
                              'Choose New PDF',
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
                        if (hasNewFile && uploadProgress > 0) ...[
                          SizedBox(height: 8.h),
                          LinearProgressIndicator(
                            value: (uploadProgress / 100).clamp(0, 1),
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
                        onPressed:
                            (isUpdating || !_hasChanges) ? null : _updateBook,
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
                                'Update Book',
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
