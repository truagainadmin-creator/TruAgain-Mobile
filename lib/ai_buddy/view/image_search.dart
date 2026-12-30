import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import '../../common/tru_again_ui.dart';
import '../../constants/colors.dart';
import '../controller/chat_controller.dart';

Color themeColor = AppColors.primaryButtonColor;
Color textColor = Colors.white;

class GPTImageSearchScreen extends StatefulWidget {
  const GPTImageSearchScreen({super.key});

  @override
  State<GPTImageSearchScreen> createState() => _GPTImageSearchScreenState();
}

class _GPTImageSearchScreenState extends State<GPTImageSearchScreen> {
  final ChatController apiService = Get.put(ChatController());
  File? _selectedImage;
  String userMessage = '';
  bool detecting = false;
  List<Map<String, dynamic>> messages = [];
  final TextEditingController _messageController = TextEditingController();

  Future<void> _pickImage(ImageSource source) async {
    final pickedFile =
        await ImagePicker().pickImage(source: source, imageQuality: 50);
    if (pickedFile != null) {
      setState(() {
        _selectedImage = File(pickedFile.path);
      });
    }
    Navigator.pop(context); // Close the modal after selecting the image
  }

  void _showImageSourceSelection() {
    showTruAgainActionSheet(
      context: context,
      eyebrowIcon: Icons.image_search_rounded,
      eyebrowText: 'THE WIZARD VISION',
      title: 'Select Image Source',
      subtitle: 'Upload or capture a document photo to analyze.',
      options: [
        TruAgainSheetOption(
          icon: Icons.photo_library_outlined,
          title: 'Select from Gallery',
          subtitle: 'Choose an existing photo from your library',
          onTap: () => _pickImage(ImageSource.gallery),
        ),
        TruAgainSheetOption(
          icon: Icons.camera_alt_outlined,
          title: 'Take a Photo',
          subtitle: 'Capture a new photo with your camera',
          iconColor: TruAgainUI.goldText,
          iconBg: TruAgainUI.goldBg,
          onTap: () => _pickImage(ImageSource.camera),
        ),
      ],
    );
  }

  detectContent() async {
    if (_selectedImage == null && userMessage.isEmpty) return;

    setState(() {
      messages.add({
        'message': userMessage,
        'sender': 'user',
      });
      detecting = true;
    });

    _messageController.clear();
    userMessage = '';

    try {
      String responseText = await apiService.sendImageToGPT4Vision(
        image: _selectedImage!,
        message: userMessage,
      );

      setState(() {
        messages.add({
          'message': responseText,
          'sender': 'gpt',
        });
        detecting = false;
      });
    } catch (error) {
      _showErrorSnackBar(error);
    }
  }

  void _showErrorSnackBar(Object error) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(error.toString()),
      backgroundColor: Colors.red,
    ));
  }

  void _removeImage() {
    setState(() {
      _selectedImage = null;
    });
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Copied to clipboard!'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: const TruAgainAppBar(
        title: 'AI Image Assistant',
        backgroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: messages.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(22),
                          decoration: TruAgainUI.cardDecoration(),
                          child: const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.image_search_rounded,
                                size: 40,
                                color: AppColors.primaryButtonColor,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'Analyze Credit Documents & Images',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: TruAgainUI.textPrimary,
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Attach a screenshot or document photo and ask The Wizard what to inspect or dispute.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: TruAgainUI.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final message = messages[index];
                        final isUserMessage = message['sender'] == 'user';
                        return Align(
                          alignment: isUserMessage
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 5),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isUserMessage
                                  ? AppColors.primaryButtonColor
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: isUserMessage
                                  ? null
                                  : Border.all(color: TruAgainUI.border),
                            ),
                            constraints: BoxConstraints(
                              maxWidth:
                                  MediaQuery.of(context).size.width * 0.78,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  message['message'],
                                  style: TextStyle(
                                    color: isUserMessage
                                        ? Colors.white
                                        : TruAgainUI.textPrimary,
                                    fontSize: 14,
                                    height: 1.45,
                                  ),
                                ),
                                if (!isUserMessage) ...[
                                  const SizedBox(height: 8),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: InkWell(
                                      onTap: () => _copyToClipboard(
                                          message['message']),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.copy_rounded,
                                            size: 14,
                                            color:
                                                AppColors.primaryButtonColor,
                                          ),
                                          SizedBox(width: 4),
                                          Text(
                                            'Copy',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color:
                                                  AppColors.primaryButtonColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            if (detecting)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SpinKitWave(
                  color: AppColors.primaryButtonColor,
                  size: 26,
                ),
              ),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: TruAgainUI.border)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_selectedImage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8, left: 4),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: TruAgainUI.border),
                              image: DecorationImage(
                                image: FileImage(_selectedImage!),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            top: -6,
                            right: -6,
                            child: GestureDetector(
                              onTap: _removeImage,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  color: TruAgainUI.danger,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: TruAgainUI.surfaceSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: TruAgainUI.border),
                        ),
                        child: IconButton(
                          icon: const Icon(
                            Icons.add_photo_alternate_outlined,
                            color: AppColors.primaryButtonColor,
                          ),
                          onPressed: _showImageSourceSelection,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(14, 2, 4, 2),
                          decoration: BoxDecoration(
                            color: TruAgainUI.mutedSurface,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: TruAgainUI.border),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _messageController,
                                  onChanged: (value) {
                                    userMessage = value;
                                  },
                                  decoration: const InputDecoration(
                                    hintText: 'Ask about this image...',
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding:
                                        EdgeInsets.symmetric(vertical: 10),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: detecting ? null : detectContent,
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primaryButtonColor,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.arrow_upward_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ],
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
}
