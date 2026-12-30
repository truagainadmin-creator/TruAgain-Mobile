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

class UploadBookScreen extends StatefulWidget {
  const UploadBookScreen({super.key});

  @override
  State<UploadBookScreen> createState() => _UploadBookScreenState();
}

class _UploadBookScreenState extends State<UploadBookScreen> {
  final TextEditingController titleController = TextEditingController();
  final TextEditingController authorController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();

  PlatformFile? selectedFile;
  PlatformFile? selectedThumbnail;
  final FirebaseStorage storage = FirebaseStorage.instance;
  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  bool isUploading = false;

  @override
  void dispose() {
    titleController.dispose();
    authorController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (result != null) {
      setState(() => selectedFile = result.files.first);
    }
  }

  Future<void> _pickThumbnail() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result != null) {
      setState(() => selectedThumbnail = result.files.first);
    }
  }

  Future<void> _uploadFiles() async {
    if (titleController.text.trim().isEmpty ||
        authorController.text.trim().isEmpty) {
      showAdminSnack(
        context,
        'Please enter a book title and author.',
        isError: true,
      );
      return;
    }

    if (selectedFile == null || selectedThumbnail == null) {
      showAdminSnack(
        context,
        'Please select both a cover image and a PDF file.',
        isError: true,
      );
      return;
    }

    setState(() => isUploading = true);

    try {
      final String fileName = path.basename(selectedFile!.path!);
      final String thumbnailName =
          'thumb_${path.basename(selectedThumbnail!.path!)}';

      final File file = File(selectedFile!.path!);
      final File thumbnail = File(selectedThumbnail!.path!);

      final TaskSnapshot fileUploadTask = await storage
          .ref('books/${titleController.text.trim()}/$fileName')
          .putFile(file);
      final String fileUrl = await fileUploadTask.ref.getDownloadURL();

      final TaskSnapshot thumbnailUploadTask = await storage
          .ref('books/${titleController.text.trim()}/$thumbnailName')
          .putFile(thumbnail);
      final String thumbnailUrl =
          await thumbnailUploadTask.ref.getDownloadURL();

      final DocumentReference bookRef =
          await firestore.collection('books').add({
        'name': titleController.text.trim(),
        'author': authorController.text.trim(),
        'description': descriptionController.text.trim(),
        'url': fileUrl,
        'image': thumbnailUrl,
      });

      await bookRef.update({'bookId': bookRef.id});

      if (mounted) {
        Navigator.of(context).pop();
        showAdminSnack(context, 'Book uploaded successfully!', isSuccess: true);
      }
    } catch (e) {
      if (mounted) {
        showAdminSnack(context, 'Error uploading book: $e', isError: true);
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
        title: 'Upload Book',
        showBottomDivider: true,
      ),
      body: Column(
        children: [
          const TruAgainAdminHeroBanner(
            eyebrowIcon: Icons.menu_book_outlined,
            eyebrowText: 'TruAgain Library',
            title: 'Upload Book',
            subtitle:
                'Add a new PDF guidebook and cover artwork to The Auditorium.',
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
                        const AdminFieldLabel('Book Title'),
                        TextField(
                          controller: titleController,
                          decoration: TruAgainUI.inputDecoration(
                            hintText: 'Enter book title',
                          ),
                        ),
                        SizedBox(height: 14.h),
                        const AdminFieldLabel('Author'),
                        TextField(
                          controller: authorController,
                          decoration: TruAgainUI.inputDecoration(
                            hintText: 'Enter author name',
                          ),
                        ),
                        SizedBox(height: 14.h),
                        const AdminFieldLabel('Description'),
                        TextField(
                          controller: descriptionController,
                          maxLines: 4,
                          decoration: TruAgainUI.inputDecoration(
                            hintText: 'Enter book description',
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 14.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(16.w),
                    decoration: AdminDesign.cardDecoration(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AdminFieldLabel('Cover Image'),
                        TruAgainUploadBox(
                          icon: Icons.upload_rounded,
                          title: 'Click to upload cover artwork',
                          subtitle: 'PNG, JPG or WEBP',
                          selectedFileName: selectedThumbnail?.name,
                          onTap: _pickThumbnail,
                        ),
                        SizedBox(height: 16.h),
                        const AdminFieldLabel('Book PDF File'),
                        TruAgainUploadBox(
                          icon: Icons.picture_as_pdf_outlined,
                          title: 'Click to upload Book PDF',
                          subtitle: 'Select a .pdf document',
                          selectedFileName: selectedFile?.name,
                          onTap: _pickFile,
                        ),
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
                                'Upload Book',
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
