import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../common/tru_again_ui.dart';
import '../../constants/colors.dart';
import '../controller/chat_controller.dart';
import '../model/message_model.dart';

class _ChatSessionSummary {
  final String key;
  final String title;
  final String preview;
  final int messageCount;
  final int lastTimestampMs;
  final int numericOrder;

  const _ChatSessionSummary({
    required this.key,
    required this.title,
    required this.preview,
    required this.messageCount,
    required this.lastTimestampMs,
    required this.numericOrder,
  });
}

/// Right-hand sidebar displaying cached previous conversations for The Wizard AI.
class CustomDrawer extends StatefulWidget {
  final Future<void> Function()? onCreateNewChat;

  const CustomDrawer({
    super.key,
    this.onCreateNewChat,
  });

  @override
  State<CustomDrawer> createState() => _CustomDrawerState();
}

class _CustomDrawerState extends State<CustomDrawer> {
  final ChatController chatController = Get.find<ChatController>();
  final TextEditingController _searchController = TextEditingController();

  List<_ChatSessionSummary> _summaries = const [];
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadSummaries();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  int _parseTimestamp(dynamic raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) {
      return int.tryParse(raw) ??
          (DateTime.tryParse(raw)?.millisecondsSinceEpoch ?? 0);
    }
    return 0;
  }

  int _parseChatIndex(String key) {
    if (key.startsWith('chat')) {
      return int.tryParse(key.substring(4)) ?? -1;
    }
    return -1;
  }

  String _collapseWhitespace(String input) =>
      input.replaceAll(RegExp(r'\s+'), ' ').trim();

  Future<void> _loadSummaries() async {
    await chatController.syncChatsFromFirestore();
    chatController.getPreviousChat();
    final keys = List<String>.from(chatController.previousChat);

    final loaded = await Future.wait(
      keys.map((key) async {
        final msgs = await chatController.localStorageController.getChat(key);
        final validMsgs = msgs
            .where((m) => !m.isError && m.content.trim().isNotEmpty)
            .toList();

        Message? firstUser;
        for (final m in validMsgs) {
          if (m.role == 'user') {
            firstUser = m;
            break;
          }
        }
        final firstAny = validMsgs.isNotEmpty ? validMsgs.first : null;
        final lastAny = msgs.isNotEmpty ? msgs.last : null;

        final rawTitle = (firstUser?.content ?? firstAny?.content ?? '').trim();
        final title = rawTitle.isEmpty
            ? 'New conversation'
            : _collapseWhitespace(rawTitle);

        String preview = 'No messages yet';
        if (validMsgs.isNotEmpty) {
          preview = _collapseWhitespace(validMsgs.last.content);
        } else if (lastAny != null && lastAny.content.trim().isNotEmpty) {
          preview = _collapseWhitespace(lastAny.content);
        }

        int latestTs = 0;
        for (final m in msgs) {
          final ts = _parseTimestamp(m.timestamp);
          if (ts > latestTs) latestTs = ts;
        }

        return _ChatSessionSummary(
          key: key,
          title: title,
          preview: preview,
          messageCount: validMsgs.length,
          lastTimestampMs: latestTs,
          numericOrder: _parseChatIndex(key),
        );
      }),
    );

    loaded.sort((a, b) {
      final tsCompare = b.lastTimestampMs.compareTo(a.lastTimestampMs);
      if (tsCompare != 0) return tsCompare;
      return b.numericOrder.compareTo(a.numericOrder);
    });

    if (mounted) {
      setState(() {
        _summaries = loaded;
        _isLoading = false;
      });
    }
  }

  Future<void> _handleCreateNewChat() async {
    Navigator.of(context).pop();
    if (widget.onCreateNewChat != null) {
      await widget.onCreateNewChat!();
      return;
    }
    final nextKey = chatController.createNewChatId();
    await chatController.addMessage(nextKey, null);
    chatController.previousChat.add(nextKey);
    chatController.selectedChat.value = nextKey;
    chatController.messages.clear();
  }

  Future<void> _selectChat(_ChatSessionSummary summary) async {
    chatController.selectedChat.value = summary.key;
    await chatController.getChat(summary.key);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _confirmAndDelete(_ChatSessionSummary summary) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 24.h),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18.r),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TruAgainSheetHeader(
              eyebrowIcon: Icons.delete_outline_rounded,
              eyebrowText: 'Chat History',
              title: 'Delete Conversation?',
              subtitle: 'This permanently removes it from your device.',
              onClose: () => Navigator.of(dialogContext).pop(false),
            ),
            Padding(
              padding: EdgeInsets.all(18.w),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: TruAgainUI.surfaceSoft,
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(color: TruAgainUI.border),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 32.w,
                          height: 32.w,
                          decoration: BoxDecoration(
                            color: TruAgainUI.dangerBg,
                            borderRadius: BorderRadius.circular(9.r),
                          ),
                          child: Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 16.sp,
                            color: TruAgainUI.danger,
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                summary.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w700,
                                  color: TruAgainUI.textPrimary,
                                  height: 1.35,
                                ),
                              ),
                              SizedBox(height: 3.h),
                              Text(
                                '${_formatTime(summary.lastTimestampMs)} • ${summary.messageCount} ${summary.messageCount == 1 ? 'msg' : 'msgs'}',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  fontWeight: FontWeight.w600,
                                  color: TruAgainUI.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 18.h),
                  Row(
                    children: [
                      Expanded(
                        child: TruAgainSecondaryButton(
                          label: 'Cancel',
                          height: 44.h,
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(false),
                        ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: SizedBox(
                          height: 44.h,
                          child: ElevatedButton.icon(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(true),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 17.sp,
                            ),
                            label: Text(
                              'Delete',
                              style: TextStyle(
                                fontSize: 13.5.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TruAgainUI.danger,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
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
    if (confirmed != true) return;

    final wasSelected = chatController.selectedChat.value == summary.key;
    await chatController.removeChat(summary.key);
    if (wasSelected) {
      final remaining = _summaries
          .where((item) => item.key != summary.key)
          .toList();
      if (remaining.isNotEmpty) {
        chatController.selectedChat.value = remaining.first.key;
        await chatController.getChat(remaining.first.key);
      } else {
        chatController.selectedChat.value = '';
        chatController.messages.clear();
      }
    }
    await _loadSummaries();
  }

  String _formatTime(int timestampMs) {
    if (timestampMs <= 0) return 'Draft';
    return timeago.format(DateTime.fromMillisecondsSinceEpoch(timestampMs));
  }

  @override
  Widget build(BuildContext context) {
    final drawerWidth = (MediaQuery.sizeOf(context).width * 0.84).clamp(
      290.0,
      360.0,
    );
    final query = _searchQuery.trim().toLowerCase();
    final filtered = query.isEmpty
        ? _summaries
        : _summaries
            .where(
              (s) =>
                  s.title.toLowerCase().contains(query) ||
                  s.preview.toLowerCase().contains(query),
            )
            .toList();

    return Drawer(
      width: drawerWidth,
      backgroundColor: TruAgainUI.pageBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(22.r)),
      ),
      child: Column(
        children: [
          _buildHeader(),
          _buildSearchField(),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2.2))
                : filtered.isEmpty
                    ? _buildEmptyState(isSearching: query.isNotEmpty)
                    : ListView.separated(
                        padding: EdgeInsets.fromLTRB(14.w, 6.h, 14.w, 20.h),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => SizedBox(height: 10.h),
                        itemBuilder: (context, index) =>
                            _buildSessionCard(filtered[index]),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      color: AppColors.trustNavy,
      padding: EdgeInsets.fromLTRB(
        16.w,
        MediaQuery.paddingOf(context).top + 14.h,
        14.w,
        16.h,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34.w,
                height: 34.w,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(
                    color: AppColors.achievementGold.withValues(alpha: 0.35),
                  ),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 17.sp,
                  color: AppColors.achievementGold,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'THE WIZARD AI',
                      style: TextStyle(
                        fontSize: 10.sp,
                        fontWeight: FontWeight.w700,
                        color: AppColors.achievementGold,
                        letterSpacing: 0.9,
                      ),
                    ),
                    SizedBox(height: 1.h),
                    Text(
                      'Chat History',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999.r),
                ),
                child: Text(
                  '${_summaries.length}',
                  style: TextStyle(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              SizedBox(width: 6.w),
              InkWell(
                onTap: () => Navigator.of(context).pop(),
                borderRadius: BorderRadius.circular(10.r),
                child: Padding(
                  padding: EdgeInsets.all(6.w),
                  child: Icon(
                    Icons.close_rounded,
                    size: 20.sp,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          SizedBox(
            width: double.infinity,
            height: 44.h,
            child: ElevatedButton.icon(
              onPressed: _handleCreateNewChat,
              icon: Icon(Icons.add_rounded, size: 19.sp),
              label: Text(
                'Start New Chat',
                style: TextStyle(
                  fontSize: 13.5.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.confidenceBlue,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: EdgeInsets.fromLTRB(14.w, 12.h, 14.w, 8.h),
      child: TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _searchQuery = value),
        style: TextStyle(
          fontSize: 13.sp,
          color: TruAgainUI.textPrimary,
        ),
        decoration: InputDecoration(
          hintText: 'Search old chats...',
          hintStyle: TextStyle(
            fontSize: 12.5.sp,
            color: TruAgainUI.hint,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 18.sp,
            color: TruAgainUI.textSecondary,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                  icon: Icon(
                    Icons.clear_rounded,
                    size: 16.sp,
                    color: TruAgainUI.textSecondary,
                  ),
                )
              : null,
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          contentPadding: EdgeInsets.symmetric(
            horizontal: 12.w,
            vertical: 10.h,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: const BorderSide(color: TruAgainUI.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: const BorderSide(color: TruAgainUI.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: const BorderSide(
              color: AppColors.confidenceBlue,
              width: 1.4,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSessionCard(_ChatSessionSummary summary) {
    return Obx(() {
      final isActive = chatController.selectedChat.value == summary.key;

      return Material(
        color: isActive ? TruAgainUI.blueBg : Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        child: InkWell(
          onTap: () => _selectChat(summary),
          borderRadius: BorderRadius.circular(14.r),
          child: Container(
            padding: EdgeInsets.fromLTRB(12.w, 11.h, 8.w, 11.h),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14.r),
              border: Border.all(
                color: isActive
                    ? AppColors.confidenceBlue.withValues(alpha: 0.45)
                    : TruAgainUI.border,
                width: isActive ? 1.3 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34.w,
                  height: 34.w,
                  margin: EdgeInsets.only(top: 1.h),
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppColors.confidenceBlue
                        : TruAgainUI.surfaceSoft,
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Icon(
                    isActive
                        ? Icons.auto_awesome_rounded
                        : Icons.chat_bubble_outline_rounded,
                    size: 16.sp,
                    color: isActive ? Colors.white : AppColors.trustNavy,
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              summary.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w700,
                                color: isActive
                                    ? AppColors.trustNavy
                                    : TruAgainUI.textPrimary,
                              ),
                            ),
                          ),
                          if (isActive) ...[
                            SizedBox(width: 6.w),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 6.w,
                                vertical: 2.h,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.confidenceBlue,
                                borderRadius: BorderRadius.circular(6.r),
                              ),
                              child: Text(
                                'Active',
                                style: TextStyle(
                                  fontSize: 9.5.sp,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      SizedBox(height: 3.h),
                      Text(
                        summary.preview,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          color: TruAgainUI.textSecondary,
                          height: 1.35,
                        ),
                      ),
                      SizedBox(height: 7.h),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 12.sp,
                            color: TruAgainUI.hint,
                          ),
                          SizedBox(width: 4.w),
                          Expanded(
                            child: Text(
                              '${_formatTime(summary.lastTimestampMs)} • ${summary.messageCount} ${summary.messageCount == 1 ? 'msg' : 'msgs'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5.sp,
                                fontWeight: FontWeight.w600,
                                color: TruAgainUI.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Delete conversation',
                  onPressed: () => _confirmAndDelete(summary),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.all(6.w),
                  constraints: BoxConstraints(
                    minWidth: 32.w,
                    minHeight: 32.w,
                  ),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 18.sp,
                    color: TruAgainUI.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildEmptyState({required bool isSearching}) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 28.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56.w,
              height: 56.w,
              decoration: BoxDecoration(
                color: TruAgainUI.blueBg,
                borderRadius: BorderRadius.circular(16.r),
              ),
              child: Icon(
                isSearching ? Icons.search_off_rounded : Icons.forum_outlined,
                size: 26.sp,
                color: AppColors.confidenceBlue,
              ),
            ),
            SizedBox(height: 12.h),
            Text(
              isSearching
                  ? 'No matching chats'
                  : 'No saved conversations yet',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5.sp,
                fontWeight: FontWeight.w700,
                color: TruAgainUI.textPrimary,
              ),
            ),
            SizedBox(height: 5.h),
            Text(
              isSearching
                  ? 'Try a different keyword from an earlier question or reply.'
                  : 'Start a conversation with The Wizard and it will be cached here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.sp,
                color: TruAgainUI.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
