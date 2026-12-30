import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/subscription_required_dialog.dart';
import 'package:truagain/common/tru_again_membership.dart';
import 'package:truagain/common/tru_again_network_image.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/frat_houuse/controller/frat_house_controller.dart';
import 'package:truagain/profile/controller/profile_controller.dart';

import '../controller/chat_controller.dart';
import '../model/message_model.dart';
import '../widgets/custom_drawer.dart';

class _WizardPromptItem {
  final String title;
  final String subtitle;
  final String prompt;

  const _WizardPromptItem({
    required this.title,
    required this.subtitle,
    required this.prompt,
  });
}

const List<_WizardPromptItem> _kWizardStarterPrompts = [
  _WizardPromptItem(
    title: 'Dispute a collection account',
    subtitle: 'Step-by-step FCRA validation & bureau dispute guidance',
    prompt:
        'How do I dispute an inaccurate collection account on my credit report?',
  ),
  _WizardPromptItem(
    title: 'Goodwill late-payment letter',
    subtitle: 'Draft a polite adjustment request for a creditor',
    prompt:
        'Help me write a professional goodwill letter asking a creditor to remove a single late payment.',
  ),
  _WizardPromptItem(
    title: 'Credit utilization strategy',
    subtitle: 'Optimize balances across cards to boost scores faster',
    prompt:
        'Explain how credit utilization works and the fastest way to lower it before statement closing dates.',
  ),
  _WizardPromptItem(
    title: 'Respond to a debt collector',
    subtitle: 'Understand debt validation & what to watch out for',
    prompt:
        'What steps should I take immediately if a debt collector contacts me or threatens legal action?',
  ),
];

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _composerFocusNode = FocusNode();
  final ChatController chatController = Get.put(ChatController());
  final TextEditingController textFieldController = TextEditingController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final RxBool loading = false.obs;

  @override
  void initState() {
    super.initState();
    _initChats();
  }

  Future<void> _initChats() async {
    if (chatController.localStorageController.prefs == null) {
      await chatController.localStorageController.initPrefs();
    }
    await chatController.syncChatsFromFirestore();
    chatController.getPreviousChat();
    if (chatController.selectedChat.value.isEmpty &&
        chatController.previousChat.isNotEmpty) {
      final latestKey = chatController.previousChat.last;
      chatController.selectedChat.value = latestKey;
      await chatController.getChat(latestKey);
    }

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      if (Get.isRegistered<PostsContoller>()) {
        final postsCtrl = Get.find<PostsContoller>();
        if (postsCtrl.currentUser.value == null) {
          postsCtrl.fetchCurrentUser(uid);
        }
      }
      if (Get.isRegistered<ProfileController>()) {
        final profileCtrl = Get.find<ProfileController>();
        if (profileCtrl.userModel.value == null) {
          profileCtrl.fetchUser();
        }
      }
    }
  }

  @override
  void dispose() {
    _composerFocusNode.dispose();
    textFieldController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool _hasActiveAccess() {
    final user = (Get.isRegistered<PostsContoller>()
            ? Get.find<PostsContoller>().currentUser.value
            : null) ??
        (Get.isRegistered<ProfileController>()
            ? Get.find<ProfileController>().userModel.value
            : null);
    return hasActiveMembership(user);
  }

  Future<String> _ensureActiveChat() async {
    if (chatController.localStorageController.prefs == null) {
      await chatController.localStorageController.initPrefs();
    }
    if (chatController.selectedChat.value.isNotEmpty) {
      return chatController.selectedChat.value;
    }
    chatController.getPreviousChat();
    final nextKey = chatController.createNewChatId();
    await chatController.addMessage(nextKey, null);
    chatController.previousChat.add(nextKey);
    chatController.selectedChat.value = nextKey;
    chatController.getChat(nextKey);
    return nextKey;
  }

  Future<void> _createNewChat() async {
    if (!_hasActiveAccess()) {
      showSubscriptionRequiredDialog(context);
      return;
    }
    if (chatController.localStorageController.prefs == null) {
      await chatController.localStorageController.initPrefs();
    }
    chatController.getPreviousChat();
    final nextKey = chatController.createNewChatId();
    await chatController.addMessage(nextKey, null);
    chatController.previousChat.add(nextKey);
    chatController.selectedChat.value = nextKey;
    chatController.messages.clear();
  }

  Future<void> _sendTextMessage([String? overridePrompt]) async {
    final prompt = (overridePrompt ?? textFieldController.text).trim();
    if (prompt.isEmpty || loading.value) return;

    if (!_hasActiveAccess()) {
      showSubscriptionRequiredDialog(context);
      return;
    }

    FocusScope.of(context).unfocus();
    loading.value = true;
    try {
      final chatKey = await _ensureActiveChat();
      if (overridePrompt == null) {
        textFieldController.clear();
      }

      await chatController.addMessage(
        chatKey,
        Message(
          content: prompt,
          role: 'user',
          timestamp: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      await chatController.getChat(chatKey);
      await chatController.generateResponse(prompt);
    } finally {
      loading.value = false;
    }
  }

  Future<void> _retryPromptFromError(int errorIndex) async {
    if (loading.value || chatController.isLoadingChatResponse.value) return;
    final chatKey = chatController.selectedChat.value;
    if (chatKey.isEmpty || errorIndex <= 0) return;

    String? retryPrompt;
    for (int i = errorIndex - 1; i >= 0; i--) {
      final candidate = chatController.messages[i];
      if (candidate.role == 'user' && candidate.content.trim().isNotEmpty) {
        retryPrompt = candidate.content.trim();
        break;
      }
    }
    if (retryPrompt == null) return;

    final updated = List<Message>.from(chatController.messages)
      ..removeAt(errorIndex);
    await chatController.localStorageController.saveChatList(chatKey, updated);
    await chatController.getChat(chatKey);

    loading.value = true;
    try {
      await chatController.generateResponse(retryPrompt);
    } finally {
      loading.value = false;
    }
  }

  Future<void> _sendImageMessage(File imageFile, String question) async {
    if (loading.value) return;
    if (!_hasActiveAccess()) {
      showSubscriptionRequiredDialog(context);
      return;
    }

    final resolvedPrompt =
        question.trim().isNotEmpty ? question.trim() : 'Describe this image';
    loading.value = true;
    try {
      final chatKey = await _ensureActiveChat();
      final uploadedUrl = await chatController.uploadWizardImage(imageFile);
      await chatController.addMessage(
        chatKey,
        Message(
          content: resolvedPrompt,
          role: 'user',
          timestamp: DateTime.now().millisecondsSinceEpoch,
          imagePath: uploadedUrl ?? imageFile.path,
        ),
      );
      await chatController.getChat(chatKey);

      final reply = await chatController.sendImageToGPT4Vision(
        image: imageFile,
        message: resolvedPrompt,
      );

      await chatController.addMessage(
        chatKey,
        Message(
          content: reply,
          role: 'assistant',
          timestamp: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      await chatController.getChat(chatKey);
      await chatController.syncChatNow(chatKey);
    } catch (e) {
      final errorMessage = e.toString().replaceFirst('Exception: ', '').trim();
      final displayError = errorMessage.isNotEmpty
          ? errorMessage
          : 'Could not analyze this image. Please try again.';
      await chatController.addMessage(
        chatController.selectedChat.value,
        Message(
          content: displayError,
          role: 'assistant',
          timestamp: DateTime.now().millisecondsSinceEpoch,
          isError: true,
        ),
      );
      await chatController.getChat(chatController.selectedChat.value);
      if (mounted) {
        showTruAgainSnack(
          context,
          displayError,
          isError: true,
        );
      }
    } finally {
      loading.value = false;
    }
  }

  void _openImagePromptModal() {
    if (!_hasActiveAccess()) {
      showSubscriptionRequiredDialog(context);
      return;
    }

    File? pickedImage;
    final questionController =
        TextEditingController(text: textFieldController.text.trim());

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> pickFrom(ImageSource source) async {
              final file = await ImagePicker().pickImage(
                source: source,
                imageQuality: 60,
              );
              if (file != null) {
                setModalState(() => pickedImage = File(file.path));
              }
            }

            return Dialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              insetPadding: EdgeInsets.symmetric(horizontal: 18.w),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20.r),
              ),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      color: AppColors.trustNavy,
                      padding: EdgeInsets.fromLTRB(20.w, 18.h, 14.w, 18.h),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.image_search_rounded,
                                      size: 14.sp,
                                      color: AppColors.achievementGold,
                                    ),
                                    SizedBox(width: 6.w),
                                    Text(
                                      'THE WIZARD VISION',
                                      style: TextStyle(
                                        fontSize: 10.5.sp,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.achievementGold,
                                        letterSpacing: 0.9,
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 6.h),
                                Text(
                                  'Ask About an Image',
                                  style: TextStyle(
                                    fontSize: 18.sp,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(height: 4.h),
                                Text(
                                  'Upload a collection notice or credit screenshot to analyze in this chat.',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: Colors.white.withValues(alpha: 0.8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(18.w),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (pickedImage != null)
                            Container(
                              width: double.infinity,
                              padding: EdgeInsets.all(10.w),
                              decoration: BoxDecoration(
                                color: TruAgainUI.mutedSurface,
                                borderRadius: BorderRadius.circular(14.r),
                                border: Border.all(color: TruAgainUI.border),
                              ),
                              child: Column(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10.r),
                                    child: Image.file(
                                      pickedImage!,
                                      height: 170.h,
                                      width: double.infinity,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                  SizedBox(height: 8.h),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      TextButton.icon(
                                        onPressed: () =>
                                            pickFrom(ImageSource.gallery),
                                        icon: Icon(Icons.swap_horiz_rounded,
                                            size: 16.sp),
                                        label: const Text('Change Image'),
                                      ),
                                      IconButton(
                                        onPressed: () => setModalState(
                                            () => pickedImage = null),
                                        icon: Icon(
                                          Icons.delete_outline_rounded,
                                          color: TruAgainUI.danger,
                                          size: 20.sp,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            )
                          else
                            Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: () => pickFrom(ImageSource.gallery),
                                    borderRadius: BorderRadius.circular(14.r),
                                    child: Container(
                                      padding: EdgeInsets.symmetric(
                                          vertical: 20.h, horizontal: 10.w),
                                      decoration: BoxDecoration(
                                        color: TruAgainUI.mutedSurface,
                                        borderRadius:
                                            BorderRadius.circular(14.r),
                                        border: Border.all(
                                            color: TruAgainUI.border),
                                      ),
                                      child: Column(
                                        children: [
                                          Icon(
                                            Icons.photo_library_outlined,
                                            color: AppColors.confidenceBlue,
                                            size: 26.sp,
                                          ),
                                          SizedBox(height: 8.h),
                                          Text(
                                            'Gallery',
                                            style: TextStyle(
                                              fontSize: 13.sp,
                                              fontWeight: FontWeight.w700,
                                              color: TruAgainUI.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: InkWell(
                                    onTap: () => pickFrom(ImageSource.camera),
                                    borderRadius: BorderRadius.circular(14.r),
                                    child: Container(
                                      padding: EdgeInsets.symmetric(
                                          vertical: 20.h, horizontal: 10.w),
                                      decoration: BoxDecoration(
                                        color: TruAgainUI.mutedSurface,
                                        borderRadius:
                                            BorderRadius.circular(14.r),
                                        border: Border.all(
                                            color: TruAgainUI.border),
                                      ),
                                      child: Column(
                                        children: [
                                          Icon(
                                            Icons.camera_alt_outlined,
                                            color: TruAgainUI.goldText,
                                            size: 26.sp,
                                          ),
                                          SizedBox(height: 8.h),
                                          Text(
                                            'Camera',
                                            style: TextStyle(
                                              fontSize: 13.sp,
                                              fontWeight: FontWeight.w700,
                                              color: TruAgainUI.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          SizedBox(height: 14.h),
                          const TruAgainFieldLabel('Question (optional)'),
                          TextField(
                            controller: questionController,
                            maxLines: 2,
                            decoration: TruAgainUI.inputDecoration(
                              hintText: 'e.g. What should I dispute here?',
                            ),
                          ),
                          SizedBox(height: 18.h),
                          Row(
                            children: [
                              Expanded(
                                child: TruAgainSecondaryButton(
                                  label: 'Cancel',
                                  height: 46.h,
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(),
                                ),
                              ),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: TruAgainPrimaryButton(
                                  label: 'Analyze in Chat',
                                  height: 46.h,
                                  onPressed: pickedImage == null
                                      ? null
                                      : () {
                                          final selectedFile = pickedImage!;
                                          final question =
                                              questionController.text;
                                          textFieldController.clear();
                                          Navigator.of(dialogContext).pop();
                                          _sendImageMessage(
                                              selectedFile, question);
                                        },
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
          },
        );
      },
    ).whenComplete(() => questionController.dispose());
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: TruAgainUI.pageBg,
        endDrawer: CustomDrawer(onCreateNewChat: _createNewChat),
        appBar: TruAgainAppBar(
          title: 'The Wizard AI',
          backgroundColor: Colors.white,
          showBackButton: Navigator.canPop(context),
          showBottomDivider: true,
          actions: [
            _buildHeaderActionButton(
              tooltip: 'New Chat',
              icon: Icons.edit_square,
              backgroundColor: TruAgainUI.blueBg,
              borderColor: AppColors.confidenceBlue.withValues(alpha: 0.25),
              iconColor: AppColors.confidenceBlue,
              onPressed: _createNewChat,
            ),
            SizedBox(width: 8.w),
            _buildHeaderActionButton(
              tooltip: 'Chat History',
              icon: Icons.history_rounded,
              backgroundColor: TruAgainUI.backButtonFill,
              borderColor: TruAgainUI.border,
              iconColor: AppColors.trustNavy,
              onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
            ),
            SizedBox(width: 14.w),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Obx(() {
                  if (chatController.selectedChat.value.isEmpty ||
                      chatController.messages.isEmpty) {
                    return _buildWelcomeView();
                  }

                  final msgs = chatController.messages;
                  return ListView.builder(
                    reverse: true,
                    controller: _scrollController,
                    padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 12.h),
                    itemCount: msgs.length,
                    itemBuilder: (context, index) {
                      final messageIndex = msgs.length - 1 - index;
                      final message = msgs[messageIndex];
                      final isUser = message.role == 'user';
                      final isThinking = !isUser &&
                          !message.isError &&
                          message.content.trim().isEmpty &&
                          (loading.value ||
                              chatController.isLoadingChatResponse.value);

                      if (isUser) {
                        return _buildUserBubble(context, message, index);
                      }
                      if (isThinking) {
                        return _buildThinkingBubble();
                      }
                      if (message.content.trim().isEmpty) {
                        return const SizedBox.shrink();
                      }
                      if (message.isError) {
                        return _buildErrorBubble(message, messageIndex);
                      }
                      return _buildAssistantBubble(context, message, index);
                    },
                  );
                }),
              ),
              _buildComposerCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderActionButton({
    required String tooltip,
    required IconData icon,
    required Color backgroundColor,
    required Color borderColor,
    required Color iconColor,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: Center(
        child: Material(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(11.r),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(11.r),
            child: Container(
              width: 38.w,
              height: 38.w,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11.r),
                border: Border.all(color: borderColor, width: 1),
              ),
              child: Icon(
                icon,
                size: 18.sp,
                color: iconColor,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomeView() {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16.w, 20.h, 16.w, 20.h),
      child: Column(
        children: [
          const TruAgainNavyBanner(
            eyebrowIcon: Icons.auto_awesome_rounded,
            eyebrowText: 'AI CREDIT COACH',
            title: 'Ask The Wizard anything',
            subtitle:
                'Tap a credit-repair starter question below, upload a notice photo, or type your situation.',
          ),
          SizedBox(height: 16.h),
          for (final item in _kWizardStarterPrompts) ...[
            InkWell(
              onTap: () => _sendTextMessage(item.prompt),
              borderRadius: BorderRadius.circular(14.r),
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.all(14.w),
                decoration: TruAgainUI.cardDecoration(radius: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 13.5.sp,
                              fontWeight: FontWeight.w700,
                              color: TruAgainUI.textPrimary,
                            ),
                          ),
                          SizedBox(height: 3.h),
                          Text(
                            item.subtitle,
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: TruAgainUI.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 18.sp,
                      color: AppColors.confidenceBlue,
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 10.h),
          ],
        ],
      ),
    );
  }

  Widget _buildUserBubble(BuildContext context, Message message, int index) {
    final imgPath = message.imagePath?.trim() ?? '';
    final isRemoteImage = imgPath.startsWith('http');
    final hasLocalImage = !isRemoteImage &&
        imgPath.isNotEmpty &&
        File(imgPath).existsSync();
    final hasImage = isRemoteImage || hasLocalImage;
    return GestureDetector(
      onLongPress: () => _showReportBottomSheet(context, index),
      child: Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: EdgeInsets.only(bottom: 10.h, left: 48.w),
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 11.h),
          decoration: BoxDecoration(
            color: AppColors.confidenceBlue,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(16.r),
              topRight: Radius.circular(16.r),
              bottomLeft: Radius.circular(16.r),
              bottomRight: Radius.circular(4.r),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (hasImage) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10.r),
                  child: isRemoteImage
                      ? TruAgainNetworkImage(
                          imageUrl: imgPath,
                          width: 190.w,
                          height: 150.h,
                          fit: BoxFit.cover,
                          memCacheWidth: 480,
                        )
                      : Image.file(
                          File(imgPath),
                          width: 190.w,
                          height: 150.h,
                          fit: BoxFit.cover,
                        ),
                ),
                if (message.content.trim().isNotEmpty) SizedBox(height: 8.h),
              ],
              if (message.content.trim().isNotEmpty)
                SelectableText(
                  message.content,
                  style: TextStyle(
                    fontSize: 13.5.sp,
                    color: Colors.white,
                    height: 1.4,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThinkingBubble() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(bottom: 10.h, right: 48.w),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        decoration: TruAgainUI.cardDecoration(radius: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CustomLoadingIndicator(size: 16),
            SizedBox(width: 10.w),
            Text(
              'The Wizard is thinking...',
              style: TextStyle(
                fontSize: 12.5.sp,
                fontWeight: FontWeight.w600,
                color: TruAgainUI.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBubble(Message message, int messageIndex) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(bottom: 10.h, right: 24.w),
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: TruAgainUI.dangerBg,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: TruAgainUI.danger.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 24.w,
                      height: 24.w,
                      decoration: BoxDecoration(
                        color: TruAgainUI.danger,
                        borderRadius: BorderRadius.circular(7.r),
                      ),
                      child: Icon(
                        Icons.error_outline_rounded,
                        size: 14.sp,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(width: 7.w),
                    Text(
                      'The Wizard',
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w700,
                        color: TruAgainUI.danger,
                      ),
                    ),
                  ],
                ),
                InkWell(
                  onTap: () => _retryPromptFromError(messageIndex),
                  borderRadius: BorderRadius.circular(8.r),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 8.w,
                      vertical: 4.h,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.refresh_rounded,
                          size: 14.sp,
                          color: TruAgainUI.danger,
                        ),
                        SizedBox(width: 4.w),
                        Text(
                          'Retry',
                          style: TextStyle(
                            fontSize: 11.5.sp,
                            fontWeight: FontWeight.w700,
                            color: TruAgainUI.danger,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 8.h),
            SelectableText(
              message.content,
              style: TextStyle(
                fontSize: 13.sp,
                color: TruAgainUI.textPrimary,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAssistantBubble(
      BuildContext context, Message message, int index) {
    return GestureDetector(
      onLongPress: () => _showReportBottomSheet(context, index),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: EdgeInsets.only(bottom: 10.h, right: 24.w),
          padding: EdgeInsets.all(14.w),
          decoration: TruAgainUI.cardDecoration(radius: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 24.w,
                        height: 24.w,
                        decoration: BoxDecoration(
                          color: AppColors.trustNavy,
                          borderRadius: BorderRadius.circular(7.r),
                        ),
                        child: Icon(
                          Icons.auto_awesome_rounded,
                          size: 13.sp,
                          color: AppColors.achievementGold,
                        ),
                      ),
                      SizedBox(width: 7.w),
                      Text(
                        'The Wizard',
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w700,
                          color: AppColors.trustNavy,
                        ),
                      ),
                    ],
                  ),
                  InkWell(
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: message.content));
        if (mounted) {
          showTruAgainSnack(
            context,
            'Copied to clipboard',
            isSuccess: true,
          );
        }
                    },
                    borderRadius: BorderRadius.circular(8.r),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 6.w,
                        vertical: 3.h,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.copy_rounded,
                            size: 14.sp,
                            color: TruAgainUI.textSecondary,
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            'Copy',
                            style: TextStyle(
                              fontSize: 11.5.sp,
                              fontWeight: FontWeight.w600,
                              color: TruAgainUI.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              SelectableText(
                message.content,
                style: TextStyle(
                  fontSize: 13.5.sp,
                  color: TruAgainUI.textPrimary,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildComposerCard() {
    return Container(
      padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 10.h),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: TruAgainUI.border)),
      ),
      child: ListenableBuilder(
        listenable: _composerFocusNode,
        builder: (context, child) {
          final isFocused = _composerFocusNode.hasFocus;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: EdgeInsets.fromLTRB(6.w, 6.h, 6.w, 6.h),
            decoration: BoxDecoration(
              color: isFocused ? Colors.white : TruAgainUI.surfaceSoft,
              borderRadius: BorderRadius.circular(24.r),
              border: Border.all(
                color: isFocused
                    ? AppColors.confidenceBlue.withValues(alpha: 0.6)
                    : TruAgainUI.borderStrong.withValues(alpha: 0.7),
                width: isFocused ? 1.3 : 1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A09234B),
                  blurRadius: 10,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: child,
          );
        },
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Obx(
              () => Tooltip(
                message: 'Analyze image',
                child: Material(
                  color: TruAgainUI.blueBg,
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: loading.value ? null : _openImagePromptModal,
                    customBorder: const CircleBorder(),
                    child: SizedBox(
                      width: 38.w,
                      height: 38.w,
                      child: Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 19.sp,
                        color: loading.value
                            ? TruAgainUI.hint
                            : AppColors.confidenceBlue,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: TextField(
                controller: textFieldController,
                focusNode: _composerFocusNode,
                maxLines: 5,
                minLines: 1,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendTextMessage(),
                style: TextStyle(
                  fontSize: 14.sp,
                  color: TruAgainUI.textPrimary,
                  height: 1.35,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 2.w,
                    vertical: 9.h,
                  ),
                  hintText: 'Ask The Wizard anything...',
                  hintStyle: TextStyle(
                    fontSize: 13.5.sp,
                    color: TruAgainUI.hint,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ),
            SizedBox(width: 6.w),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: textFieldController,
              builder: (context, value, _) {
                return Obx(() {
                  final isBusy =
                      loading.value || chatController.isLoadingChatResponse.value;
                  final hasText = value.text.trim().isNotEmpty;
                  final enabled = hasText && !isBusy;

                  if (isBusy) {
                    return SizedBox(
                      width: 38.w,
                      height: 38.w,
                      child: const Center(
                        child: CustomLoadingIndicator(size: 18),
                      ),
                    );
                  }

                  return Tooltip(
                    message: 'Send message',
                    child: Material(
                      color: enabled
                          ? AppColors.confidenceBlue
                          : TruAgainUI.mutedSurface,
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: enabled ? () => _sendTextMessage() : null,
                        customBorder: const CircleBorder(),
                        child: SizedBox(
                          width: 38.w,
                          height: 38.w,
                          child: Icon(
                            Icons.arrow_upward_rounded,
                            size: 20.sp,
                            color: enabled ? Colors.white : TruAgainUI.hint,
                          ),
                        ),
                      ),
                    ),
                  );
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showReportBottomSheet(BuildContext context, int index) {
    showTruAgainActionSheet(
      context: context,
      eyebrowIcon: Icons.flag_outlined,
      eyebrowText: 'FEEDBACK & SAFETY',
      title: 'Message Options',
      subtitle: 'Flag inaccurate or inappropriate AI responses.',
      options: [
        TruAgainSheetOption(
          icon: Icons.report_problem_outlined,
          title: 'Report Message',
          subtitle: 'Send this response for moderation review',
          iconColor: TruAgainUI.danger,
          iconBg: TruAgainUI.dangerBg,
          onTap: () {
            Navigator.pop(context);
            _showReportDialog(context, index);
          },
        ),
      ],
    );
  }

  Future<void> _reportMessage(int index, String reason) async {
    try {
      final message =
          chatController.messages[chatController.messages.length - 1 - index];

      await _firestore.collection('reportedMessages').add({
        'messageContent': message.content,
        'messageRole': message.role,
        'messageTimestamp': message.timestamp,
        'reportReason': reason,
        'reportedAt': DateTime.now().millisecondsSinceEpoch,
        'chatId': chatController.selectedChat.value,
        'reportStatus': 'pending',
      });

      if (mounted) {
        showTruAgainSnack(
          context,
          'Message reported successfully',
          isSuccess: true,
        );
      }
    } catch (e) {
      if (mounted) {
        showTruAgainSnack(
          context,
          'Failed to report message. Please try again.',
          isError: true,
        );
      }
    }
  }

  void _showReportDialog(BuildContext context, int index) {
    const List<String> reportReasons = [
      'Inappropriate content',
      'Harassment',
      'Spam',
      'False information',
      'Hate speech',
      'Other',
    ];

    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Report Message'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: reportReasons.length,
              itemBuilder: (context, reasonIndex) {
                return ListTile(
                  title: Text(reportReasons[reasonIndex]),
                  onTap: () async {
                    Navigator.pop(dialogContext);
                    await _reportMessage(index, reportReasons[reasonIndex]);
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }
}
