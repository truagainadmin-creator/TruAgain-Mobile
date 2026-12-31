import 'dart:developer';
import 'dart:io';
import 'package:dio/dio.dart' as dio; // Alias Dio imports
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/dean_office/controller/dispute_controller.dart';
import 'package:truagain/profile/controller/profile_controller.dart';
import '../../constants/colors.dart';

class UploadDocumentScreen extends StatefulWidget {
  /// The finished letter, when the member comes from the letter screen.
  final File? letter;

  const UploadDocumentScreen({super.key, this.letter});

  @override
  _UploadDocumentScreenState createState() => _UploadDocumentScreenState();
}

class _UploadDocumentScreenState extends State<UploadDocumentScreen> {
  List<UploadFile> files = [];
  bool isUploading = false;
  List<File> _selectedFiles = [];
  bool _isLoading = false;
  String? _responseMessage;
  String? _selectedBureau;

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  
  // Credit bureau options
  final List<Map<String, String>> _bureaus = [
    {
      'name': 'Equifax',
      'address': 'Equifax Information Services LLC\nP.O. Box 740256\nAtlanta, GA 30374-0256\nUSA',
    },
    {
      'name': 'Experian',
      'address': 'Experian\nP.O. Box 4500\nAllen, TX 75013\nUSA',
    },
    {
      'name': 'TransUnion',
      'address': 'TransUnion Consumer Solutions\nP.O. Box 2000\nChester, PA 19016-2000\nUSA',
    },
  ];

  @override
  void initState() {
    super.initState();
    final letter = widget.letter;
    if (letter == null) return;
    files.add(UploadFile(
      file: PlatformFile(
        name: letter.uri.pathSegments.last,
        path: letter.path,
        size: letter.lengthSync(),
      ),
    ));
    _selectedFiles.add(letter);
    _titleController.text = 'Dispute of inaccurate credit report information';
    _descriptionController.text = 'Please see the attached dispute letter.';
  }

  Future<void> _pickFiles() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: true,
        allowCompression: false,
      );

      if (result != null && result.files.isNotEmpty) {
        print('Selected ${result.files.length} files');
        
        setState(() {
          // Add all selected files to existing files (don't clear)
          for (var platformFile in result.files) {
            if (platformFile.path != null) {
              // Check if file is already added to avoid duplicates
              bool alreadyAdded = files.any((f) => f.file.name == platformFile.name && f.file.size == platformFile.size);
              if (!alreadyAdded) {
                files.add(UploadFile(file: platformFile));
                _selectedFiles.add(File(platformFile.path!));
                print('Added file: ${platformFile.name} (${platformFile.size} bytes)');
              } else {
                print('File ${platformFile.name} already exists, skipping');
              }
            }
          }
        });
        
        if (mounted) {
          showTruAgainSnack(
            context,
            'Selected ${result.files.length} PDF file(s). Total files: ${files.length}',
            isSuccess: true,
          );
        }
      } else if (mounted) {
        showTruAgainSnack(context, 'No files selected.');
      }
    } catch (e) {
      print('Error picking files: $e');
      if (mounted) {
        showTruAgainSnack(
          context,
          'Failed to select files. Please try again.',
          isError: true,
        );
      }
    }
  }

  Future<void> _uploadFile(PlatformFile file) async {
    final dioInstance = dio.Dio();

    dio.FormData formData = dio.FormData.fromMap({
      "file": await dio.MultipartFile.fromFile(file.path!, filename: file.name),
    });

    try {
      await dioInstance.post(
        "https://your-upload-api-url.com/upload",
        data: formData,
        onSendProgress: (int sent, int total) {
          setState(() {
            files.firstWhere((f) => f.file.name == file.name).progress =
                (sent / total);
          });
        },
      );
    } catch (e) {
      print("Error uploading file: $e");
    }
  }

  Future<File> _generatePdf(String content) async {
    final pdf = pw.Document();

    // Create a PDF with the correct size (8.5x11 inches)
    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.letter, // Standard letter size 8.5x11
      build: (pw.Context context) {
        return pw.Center(
          child: pw.Text(content, style: const pw.TextStyle(fontSize: 12)),
        );
      },
    ));

    // Save the PDF to a file
    final output = await getTemporaryDirectory();
    final filePath = '${output.path}/dispute_letter.pdf';
    final file = File(filePath);
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  Future<void> _sendDisputeLetter() async {
    if (_titleController.text.isEmpty || _descriptionController.text.isEmpty) {
      showTruAgainSnack(
        context,
        'Please enter both dispute title and description.',
        isError: true,
      );
      return;
    }

    if (_selectedFiles.isEmpty) {
      showTruAgainSnack(
        context,
        'Please upload at least one PDF document for your dispute.',
        isError: true,
      );
      return;
    }

    if (_selectedBureau == null) {
      showTruAgainSnack(
        context,
        'Please select a credit bureau to send your dispute to.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final profileController = Get.put(ProfileController());
      if (profileController.userModel.value == null) {
        await profileController.fetchUser();
      }
      final memberName = profileController.userModel.value?.name.trim() ?? '';
      if (memberName.isEmpty) {
        if (mounted) {
          showTruAgainSnack(
            context,
            'Please add your full name in your profile first.',
            isError: true,
          );
        }
        return;
      }

      final letterContent = 'Dear Credit Bureau,\n\n'
          '${_titleController.text}\n\n${_descriptionController.text}\n\nSincerely,\n$memberName';

      final selectedBureauAddress = _bureaus
          .firstWhere((bureau) => bureau['name'] == _selectedBureau)['address'];

      final disputeController = Get.put(DisputeController());
      final success = await disputeController.createDispute(
        _titleController.text,
        _descriptionController.text,
        letterContent,
        uploadedPdfFiles: _selectedFiles,
        bureauAddress: selectedBureauAddress,
      );

      if (success) {
        if (mounted) {
          showTruAgainSnack(
            context,
            'Dispute submitted for review.',
            isSuccess: true,
          );
        }

        _titleController.clear();
        _descriptionController.clear();
        setState(() {
          files.clear();
          _selectedFiles.clear();
          _selectedBureau = null;
        });
      } else {
        log("Failed to submit dispute. Please try again. $success");
        if (mounted) {
          showTruAgainSnack(
            context,
            'Failed to submit dispute. Please try again.',
            isError: true,
          );
        }
      }
    } catch (e) {
      log('Error submitting dispute: $e');
      if (mounted) {
        showTruAgainSnack(
          context,
          'Your dispute could not be sent. Please try again.',
          isError: true,
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: TruAgainAppBar(
        title: 'Send Dispute',
        backgroundColor: Colors.white,
        onBackPressed: () => Navigator.of(context).pop(),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TruAgainNavyBanner(
              eyebrowIcon: Icons.upload_file_rounded,
              eyebrowText: 'DEAN OFFICE',
              title: 'Send Dispute Letter',
              subtitle:
                  'Attach your dispute PDF, select a credit bureau, and submit for admin review and PostGrid mailing.',
            ),
            SizedBox(height: 16.h),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(16.w),
              decoration: TruAgainUI.cardDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TruAgainFieldLabel('Dispute Title *'),
                  TextField(
                    controller: _titleController,
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: TruAgainUI.textPrimary,
                    ),
                    decoration: TruAgainUI.inputDecoration(
                      hintText: 'e.g. Round 1 Equifax Inaccuracy Dispute',
                      prefixIcon: Icon(
                        Icons.title_rounded,
                        size: 18.sp,
                        color: TruAgainUI.textSecondary,
                      ),
                    ),
                  ),
                  SizedBox(height: 16.h),
                  const TruAgainFieldLabel('Description *'),
                  TextField(
                    controller: _descriptionController,
                    maxLines: 4,
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: TruAgainUI.textPrimary,
                    ),
                    decoration: TruAgainUI.inputDecoration(
                      hintText:
                          'Briefly summarize the accounts or items you are disputing...',
                    ),
                  ),
                  SizedBox(height: 16.h),
                  const TruAgainFieldLabel('Select Credit Bureau *'),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    decoration: BoxDecoration(
                      color: TruAgainUI.surfaceSoft,
                      border: Border.all(color: TruAgainUI.border),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedBureau,
                        hint: Text(
                          'Select a credit bureau',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: TruAgainUI.hint,
                          ),
                        ),
                        isExpanded: true,
                        icon: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: TruAgainUI.textSecondary,
                        ),
                        items: _bureaus.map((bureau) {
                          return DropdownMenuItem<String>(
                            value: bureau['name'],
                            child: Text(
                              bureau['name']!,
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w600,
                                color: TruAgainUI.textPrimary,
                              ),
                            ),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedBureau = value;
                          });
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 14.h),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(16.w),
              decoration: TruAgainUI.cardDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Upload PDF Documents',
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w700,
                            color: TruAgainUI.textPrimary,
                          ),
                        ),
                      ),
                      if (files.isNotEmpty)
                        TextButton(
                          onPressed: () {
                            setState(() {
                              files.clear();
                              _selectedFiles.clear();
                            });
                            showTruAgainSnack(context, 'All files cleared.');
                          },
                          child: Text(
                            'Clear All',
                            style: TextStyle(
                              color: TruAgainUI.danger,
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  GestureDetector(
                    onTap: _pickFiles,
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: 16.w,
                        vertical: 22.h,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: files.isNotEmpty
                              ? TruAgainUI.successBorder
                              : AppColors.primaryButtonColor
                                  .withValues(alpha: 0.35),
                          width: 1.5,
                        ),
                        borderRadius: BorderRadius.circular(14.r),
                        color: files.isNotEmpty
                            ? TruAgainUI.successBg
                            : const Color(0xFFF5F8FF),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 48.w,
                            height: 48.w,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12.r),
                              border: Border.all(
                                color: files.isNotEmpty
                                    ? TruAgainUI.successBorder
                                    : TruAgainUI.border,
                              ),
                            ),
                            child: Icon(
                              files.isNotEmpty
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.cloud_upload_outlined,
                              size: 26.w,
                              color: files.isNotEmpty
                                  ? TruAgainUI.successText
                                  : AppColors.primaryButtonColor,
                            ),
                          ),
                          SizedBox(height: 10.h),
                          Text(
                            files.isEmpty
                                ? 'Tap to Upload PDF Files'
                                : '${files.length} PDF file(s) attached',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w700,
                              color: files.isNotEmpty
                                  ? TruAgainUI.successText
                                  : TruAgainUI.textPrimary,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            files.isEmpty
                                ? 'Select one or more dispute PDFs from your device'
                                : 'Tap again to add more PDF documents',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: TruAgainUI.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (files.isNotEmpty) ...[
                    SizedBox(height: 14.h),
                    Text(
                      'Selected Files (${files.length})',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w700,
                        color: TruAgainUI.textPrimary,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: TruAgainUI.surfaceSoft,
                        border: Border.all(color: TruAgainUI.border),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: files.length,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: TruAgainUI.border),
                        itemBuilder: (context, index) {
                          final file = files[index];
                          final fileSizeInMB = (file.file.size / (1024 * 1024))
                              .toStringAsFixed(2);

                          return ListTile(
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12.w,
                              vertical: 4.h,
                            ),
                            leading: Container(
                              width: 38.w,
                              height: 38.w,
                              decoration: BoxDecoration(
                                color: TruAgainUI.dangerBg,
                                borderRadius: BorderRadius.circular(10.r),
                              ),
                              child: Icon(
                                Icons.picture_as_pdf_rounded,
                                color: TruAgainUI.danger,
                                size: 20.sp,
                              ),
                            ),
                            title: Text(
                              file.file.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w600,
                                color: TruAgainUI.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              'PDF Document • $fileSizeInMB MB',
                              style: TextStyle(
                                fontSize: 11.sp,
                                color: TruAgainUI.textSecondary,
                              ),
                            ),
                            trailing: IconButton(
                              tooltip: 'Remove file',
                              icon: Icon(
                                Icons.close_rounded,
                                color: TruAgainUI.danger,
                                size: 20.sp,
                              ),
                              onPressed: () {
                                setState(() {
                                  files.removeAt(index);
                                  _selectedFiles.removeAt(index);
                                });
                                showTruAgainSnack(
                                  context,
                                  'Removed ${file.file.name}',
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(height: 18.h),
            TruAgainPrimaryButton(
              label: 'Send Dispute',
              icon: Icons.send_rounded,
              isLoading: _isLoading,
              onPressed: (_isLoading ||
                      _titleController.text.trim().isEmpty ||
                      _descriptionController.text.trim().isEmpty ||
                      _selectedBureau == null ||
                      files.isEmpty)
                  ? null
                  : _sendDisputeLetter,
            ),
            SizedBox(height: 24.h),
          ],
        ),
      ),
    );
  }
}

class UploadFile {
  final PlatformFile file;
  double progress = 0;

  UploadFile({required this.file});
}
