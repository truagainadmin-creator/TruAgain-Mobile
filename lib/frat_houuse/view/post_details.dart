import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:truagain/admin/widgets/admin_ui_components.dart'
    show TruAgainUserAvatar;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/tru_again_network_image.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';
import 'package:truagain/frat_houuse/controller/frat_house_controller.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../models/post_model.dart';
import '../controller/moderation_controller.dart';
import 'report_dialog.dart';

class PostDetails extends StatefulWidget {
  final String postId;

  const PostDetails({super.key, required this.postId});

  @override
  State<PostDetails> createState() => _PostDetailsState();
}

class _PostDetailsState extends State<PostDetails> {
  final PostsContoller firebaseController = Get.find<PostsContoller>();
  final TextEditingController _commentController = TextEditingController();

  bool? _optimisticLiked;
  bool? _optimisticDisliked;
  int _likeDelta = 0;
  int _dislikeDelta = 0;
  String? _lastLikesSignature;
  String? _lastDislikesSignature;

  late final Stream<PostModel> _postStream;

  @override
  void initState() {
    super.initState();
    _postStream =
        firebaseController.getPostStreamById(widget.postId).asBroadcastStream();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  String? get _currentUid =>
      FirebaseAuth.instance.currentUser?.uid ??
      firebaseController.currentUser.value?.id;

  void _syncOptimistic(PostModel post) {
    final likesSig = post.likes.join(',');
    final dislikesSig = post.dislikes.join(',');
    if (_lastLikesSignature != null &&
        (_lastLikesSignature != likesSig ||
            _lastDislikesSignature != dislikesSig)) {
      _optimisticLiked = null;
      _optimisticDisliked = null;
      _likeDelta = 0;
      _dislikeDelta = 0;
    }
    _lastLikesSignature = likesSig;
    _lastDislikesSignature = dislikesSig;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: TruAgainAppBar(
        title: 'Post & Comments',
        backgroundColor: Colors.white,
        onBackPressed: () => Navigator.of(context).pop(),
        actions: [
          Padding(
            padding: EdgeInsets.only(right: 16.w),
            child: StreamBuilder<PostModel>(
              stream: _postStream,
              builder: (context, postSnap) {
                final post = postSnap.data;
                final isOwn = post != null && post.userId == _currentUid;
                if (post == null || isOwn) return const SizedBox.shrink();
                return Container(
                  width: 38.w,
                  height: 38.w,
                  decoration: BoxDecoration(
                    color: TruAgainUI.surfaceSoft,
                    borderRadius: BorderRadius.circular(11.r),
                    border: Border.all(color: TruAgainUI.border),
                  ),
                  child: PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    tooltip: 'Post options',
                    icon: Icon(
                      Icons.more_horiz_rounded,
                      color: TruAgainUI.textPrimary,
                      size: 20.sp,
                    ),
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    onSelected: (value) {
                      if (value == 'report') {
                        showDialog(
                          context: context,
                          builder: (context) => ReportDialog(
                            contentId: widget.postId,
                            contentType: 'post',
                            reportedUserId: post.userId,
                          ),
                        );
                      } else if (value == 'block') {
                        Get.find<ModerationController>().blockUser(post.userId);
                        Navigator.of(context).pop();
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem<String>(
                        value: 'report',
                        child: Row(
                          children: [
                            Icon(Icons.flag_outlined,
                                color: TruAgainUI.goldText, size: 18.sp),
                            SizedBox(width: 8.w),
                            const Text('Report Post'),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'block',
                        child: Row(
                          children: [
                            Icon(Icons.block_rounded,
                                color: TruAgainUI.danger, size: 18.sp),
                            SizedBox(width: 8.w),
                            const Text('Block User'),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
      body: StreamBuilder<PostModel>(
        stream: _postStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CustomLoadingIndicator(size: 25));
          }

          if (snapshot.hasError) {
            if (snapshot.error.toString().contains('blocked user')) {
              return Center(
                child: Padding(
                  padding: EdgeInsets.all(24.w),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.block, size: 48.sp, color: TruAgainUI.danger),
                      SizedBox(height: 16.h),
                      Text(
                        'This post is from a blocked user',
                        style: TextStyle(
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w700,
                          color: TruAgainUI.textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        "You won't see content from blocked users.",
                        style: TextStyle(
                          fontSize: 13.5.sp,
                          color: TruAgainUI.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 20.h),
                      TruAgainPrimaryButton(
                        label: 'Go Back',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      SizedBox(height: 10.h),
                      TextButton(
                        onPressed: () => Get.toNamed('/blocked-users'),
                        child: const Text('Manage Blocked Users'),
                      ),
                    ],
                  ),
                ),
              );
            }
            return Center(
              child: Text(
                'Could not load this post. Please try again later.',
                style: TextStyle(color: TruAgainUI.textSecondary),
              ),
            );
          }

          if (!snapshot.hasData) {
            return Center(
              child: Text(
                'No post data found.',
                style: TextStyle(color: TruAgainUI.textSecondary),
              ),
            );
          }

          final post = snapshot.data!;
          _syncOptimistic(post);

          final uid = _currentUid;
          final bool serverLiked = uid != null && post.likes.contains(uid);
          final bool serverDisliked =
              uid != null && post.dislikes.contains(uid);
          final bool isLiked = _optimisticLiked ?? serverLiked;
          final bool isDisliked = _optimisticDisliked ?? serverDisliked;
          final int likesCount = (post.likes.length + _likeDelta).clamp(0, 999999);
          final int dislikesCount =
              (post.dislikes.length + _dislikeDelta).clamp(0, 999999);
          final currentUser = firebaseController.currentUser.value;

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(16.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Post Card
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(16.w),
                        decoration: TruAgainUI.cardDecoration(radius: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                TruAgainUserAvatar(
                                  imageUrl: post.userAvatar,
                                  name: post.userName,
                                  radius: 22,
                                ),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        post.userName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15.5.sp,
                                          color: TruAgainUI.textPrimary,
                                        ),
                                      ),
                                      SizedBox(height: 2.h),
                                      Text(
                                        timeago.format(post.createdAt.toDate()),
                                        style: TextStyle(
                                          color: TruAgainUI.textSecondary,
                                          fontSize: 12.sp,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (post.content.trim().isNotEmpty) ...[
                              SizedBox(height: 14.h),
                              Text(
                                post.content,
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: TruAgainUI.textBody,
                                  height: 1.45,
                                ),
                              ),
                            ],
                            if (post.mediaAttachments.isNotEmpty) ...[
                              SizedBox(height: 14.h),
                              _buildMediaAttachments(post.mediaAttachments),
                            ],
                            SizedBox(height: 14.h),
                            Divider(height: 1, color: TruAgainUI.border),
                            SizedBox(height: 12.h),
                            // Reaction pills with direct 1-tap Like <-> Dislike
                            Row(
                              children: [
                                _DetailReactionPill(
                                  icon: isLiked
                                      ? Icons.thumb_up_rounded
                                      : Icons.thumb_up_outlined,
                                  count: likesCount,
                                  isActive: isLiked,
                                  activeBg: TruAgainUI.blueBg,
                                  activeColor: AppColors.primaryButtonColor,
                                  onTap: () {
                                    final wasLiked = isLiked;
                                    final wasDisliked = isDisliked;
                                    setState(() {
                                      if (wasLiked) {
                                        _optimisticLiked = false;
                                        _optimisticDisliked = false;
                                        _likeDelta = serverLiked ? -1 : 0;
                                        _dislikeDelta =
                                            serverDisliked ? -1 : 0;
                                      } else {
                                        _optimisticLiked = true;
                                        _optimisticDisliked = false;
                                        _likeDelta = serverLiked ? 0 : 1;
                                        _dislikeDelta =
                                            (wasDisliked && serverDisliked)
                                                ? -1
                                                : 0;
                                      }
                                    });
                                    firebaseController.likePost(post.id);
                                  },
                                ),
                                SizedBox(width: 8.w),
                                _DetailReactionPill(
                                  icon: isDisliked
                                      ? Icons.thumb_down_rounded
                                      : Icons.thumb_down_outlined,
                                  count: dislikesCount,
                                  isActive: isDisliked,
                                  activeBg: TruAgainUI.dangerBg,
                                  activeColor: TruAgainUI.danger,
                                  onTap: () {
                                    final wasLiked = isLiked;
                                    final wasDisliked = isDisliked;
                                    setState(() {
                                      if (wasDisliked) {
                                        _optimisticDisliked = false;
                                        _optimisticLiked = false;
                                        _dislikeDelta =
                                            serverDisliked ? -1 : 0;
                                        _likeDelta = serverLiked ? -1 : 0;
                                      } else {
                                        _optimisticDisliked = true;
                                        _optimisticLiked = false;
                                        _dislikeDelta =
                                            serverDisliked ? 0 : 1;
                                        _likeDelta = (wasLiked && serverLiked)
                                            ? -1
                                            : 0;
                                      }
                                    });
                                    firebaseController.dislikePost(post.id);
                                  },
                                ),
                                const Spacer(),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.chat_bubble_outline_rounded,
                                      size: 15.sp,
                                      color: TruAgainUI.textSecondary,
                                    ),
                                    SizedBox(width: 5.w),
                                    Text(
                                      '${post.comments.length} Comment${post.comments.length == 1 ? '' : 's'}',
                                      style: TextStyle(
                                        fontSize: 12.5.sp,
                                        fontWeight: FontWeight.w600,
                                        color: TruAgainUI.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 14.h),

                      // Unified Comments Section Card
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(16.w),
                        decoration: TruAgainUI.cardDecoration(radius: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Comments',
                                  style: TextStyle(
                                    fontSize: 16.sp,
                                    fontWeight: FontWeight.w800,
                                    color: TruAgainUI.textPrimary,
                                  ),
                                ),
                                SizedBox(width: 8.w),
                                TruAgainBadgeChip.blue(
                                    '${post.comments.length}'),
                                const Spacer(),
                                Text(
                                  'Discussion',
                                  style: TextStyle(
                                    fontSize: 11.5.sp,
                                    fontWeight: FontWeight.w600,
                                    color: TruAgainUI.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 12.h),
                            Divider(height: 1, color: TruAgainUI.border),
                            if (post.comments.isEmpty)
                              Padding(
                                padding: EdgeInsets.symmetric(vertical: 24.h),
                                child: Center(
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 44.w,
                                        height: 44.w,
                                        decoration: const BoxDecoration(
                                          color: TruAgainUI.blueBg,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.chat_bubble_outline_rounded,
                                          size: 20.sp,
                                          color: AppColors.primaryButtonColor,
                                        ),
                                      ),
                                      SizedBox(height: 10.h),
                                      Text(
                                        'No comments yet',
                                        style: TextStyle(
                                          fontSize: 14.sp,
                                          fontWeight: FontWeight.w700,
                                          color: TruAgainUI.textPrimary,
                                        ),
                                      ),
                                      SizedBox(height: 3.h),
                                      Text(
                                        'Be the first to share your thoughts below.',
                                        style: TextStyle(
                                          fontSize: 12.5.sp,
                                          color: TruAgainUI.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else
                              ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                padding: EdgeInsets.only(top: 12.h),
                                itemCount: post.comments.length,
                                separatorBuilder: (_, __) => Divider(
                                  height: 22.h,
                                  color: TruAgainUI.border,
                                ),
                                itemBuilder: (context, index) => CommentWidget(
                                  postId: post.id,
                                  comment: post.comments[index],
                                  controller: firebaseController,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Unified Pill Bottom Comment Composer
              Container(
                padding: EdgeInsets.fromLTRB(14.w, 10.h, 14.w, 10.h),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: TruAgainUI.border)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x0A09234B),
                      blurRadius: 10,
                      offset: Offset(0, -2),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(bottom: 3.h),
                        child: TruAgainUserAvatar(
                          imageUrl: currentUser?.userAvatar,
                          name: currentUser?.displayName ?? 'You',
                          radius: 17,
                        ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: _ComposerPillField(
                          controller: _commentController,
                          hintText: 'Write a comment...',
                          onSend: () {
                            final text = _commentController.text.trim();
                            if (text.isEmpty) return;
                            firebaseController.addComment(post.id, text);
                            _commentController.clear();
                            FocusScope.of(context).unfocus();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // Method to build media attachments display
  Widget _buildMediaAttachments(List<MediaAttachment> attachments) {
    if (attachments.isEmpty) return const SizedBox();
    
    return Container(
      constraints: BoxConstraints(maxHeight: 300.h),
      child: attachments.length == 1 
          ? _buildSingleMediaAttachment(attachments.first)
          : _buildMultipleMediaAttachments(attachments),
    );
  }

  Widget _buildSingleMediaAttachment(MediaAttachment attachment) {
    switch (attachment.type) {
      case MediaType.image:
        return TruAgainNetworkImage(
          imageUrl: attachment.url,
          width: double.infinity,
          height: 250.h,
          fit: BoxFit.cover,
          borderRadius: BorderRadius.circular(12.r),
        );
      case MediaType.video:
        return Container(
          width: double.infinity,
          height: 250.h,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (attachment.thumbnailUrl != null)
                TruAgainNetworkImage(
                  imageUrl: attachment.thumbnailUrl!,
                  width: double.infinity,
                  height: 250.h,
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.circular(12.r),
                ),
              Container(
                padding: EdgeInsets.all(20.w),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(35.r),
                ),
                child: Icon(
                  Icons.play_arrow,
                  color: Colors.white,
                  size: 50.sp,
                ),
              ),
              Positioned(
                bottom: 10.h,
                right: 10.w,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(15.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.videocam, color: Colors.white, size: 14.sp),
                      SizedBox(width: 6.w),
                      Text(
                        'Video',
                        style: TextStyle(color: Colors.white, fontSize: 12.sp),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      case MediaType.document:
        return Container(
          width: double.infinity,
          padding: EdgeInsets.all(20.w),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: Colors.grey[300]!),
          ),
          child: Row(
            children: [
              Icon(
                Icons.description,
                color: Colors.blue,
                size: 50.sp,
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      attachment.fileName,
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (attachment.fileSize != null) ...[
                      SizedBox(height: 6.h),
                      Text(
                        _formatFileSize(attachment.fileSize!),
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: () {
                  // Handle download action
                  // You can implement URL launcher here to download the file
                },
                icon: Icon(
                  Icons.download,
                  color: Colors.blue,
                  size: 24.sp,
                ),
              ),
            ],
          ),
        );
    }
  }

  Widget _buildMultipleMediaAttachments(List<MediaAttachment> attachments) {
    return SizedBox(
      height: 180.h,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: attachments.length,
        itemBuilder: (context, index) {
          MediaAttachment attachment = attachments[index];
          return Container(
            width: 150.w,
            margin: EdgeInsets.only(right: 10.w),
            child: _buildMiniMediaAttachment(attachment),
          );
        },
      ),
    );
  }

  Widget _buildMiniMediaAttachment(MediaAttachment attachment) {
    switch (attachment.type) {
      case MediaType.image:
        return TruAgainNetworkImage(
          imageUrl: attachment.url,
          width: 150.w,
          height: 180.h,
          fit: BoxFit.cover,
          borderRadius: BorderRadius.circular(10.r),
        );
      case MediaType.video:
        return Container(
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (attachment.thumbnailUrl != null)
                TruAgainNetworkImage(
                  imageUrl: attachment.thumbnailUrl!,
                  width: 150.w,
                  height: 180.h,
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.circular(10.r),
                ),
              Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: 40.sp,
              ),
            ],
          ),
        );
      case MediaType.document:
        return Container(
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(color: Colors.grey[300]!),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.description,
                color: Colors.blue,
                size: 40.sp,
              ),
              SizedBox(height: 10.h),
              Text(
                attachment.fileName,
                style: TextStyle(fontSize: 12.sp),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}

class _DetailReactionPill extends StatelessWidget {
  final IconData icon;
  final int count;
  final bool isActive;
  final Color activeBg;
  final Color activeColor;
  final VoidCallback onTap;

  const _DetailReactionPill({
    required this.icon,
    required this.count,
    required this.isActive,
    required this.activeBg,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10.r),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: isActive ? activeBg : TruAgainUI.surfaceSoft,
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(
            color: isActive
                ? activeColor.withValues(alpha: 0.35)
                : TruAgainUI.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16.sp,
              color: isActive ? activeColor : TruAgainUI.textSecondary,
            ),
            SizedBox(width: 5.w),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 12.5.sp,
                fontWeight: FontWeight.w700,
                color: isActive ? activeColor : TruAgainUI.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CommentWidget extends StatefulWidget {
  final String postId;
  final CommentModel comment;
  final PostsContoller controller;

  const CommentWidget({
    super.key,
    required this.postId,
    required this.comment,
    required this.controller,
  });

  @override
  State<CommentWidget> createState() => _CommentWidgetState();
}

class _CommentWidgetState extends State<CommentWidget> {
  bool _showReplies = false;
  final TextEditingController _replyController = TextEditingController();
  final FocusNode _replyFocusNode = FocusNode();
  bool? _optimisticLiked;
  int _likeDelta = 0;

  @override
  void didUpdateWidget(covariant CommentWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.comment.likes.length != widget.comment.likes.length) {
      _optimisticLiked = null;
      _likeDelta = 0;
    }
  }

  @override
  void dispose() {
    _replyController.dispose();
    _replyFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ??
        widget.controller.currentUser.value?.id;
    final bool serverLiked =
        uid != null && widget.comment.likes.contains(uid);
    final bool isLiked = _optimisticLiked ?? serverLiked;
    final int likeCount =
        (widget.comment.likes.length + _likeDelta).clamp(0, 999999);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TruAgainUserAvatar(
              imageUrl: widget.comment.userAvatar,
              name: widget.comment.userName,
              radius: 17,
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
                          widget.comment.userName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5.sp,
                            color: TruAgainUI.textPrimary,
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        timeago.format(widget.comment.createdAt.toDate()),
                        style: TextStyle(
                          color: TruAgainUI.textSecondary,
                          fontSize: 11.sp,
                        ),
                      ),
                      if (uid != null && uid != widget.comment.userId) ...[
                        SizedBox(width: 4.w),
                        InkWell(
                          onTap: () {
                            showDialog(
                              context: context,
                              builder: (_) => ReportDialog(
                                contentId: widget.comment.id,
                                contentType: 'comment',
                                reportedUserId: widget.comment.userId,
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(6.r),
                          child: Padding(
                            padding: EdgeInsets.all(4.w),
                            child: Icon(
                              Icons.flag_outlined,
                              size: 14.sp,
                              color: TruAgainUI.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  SizedBox(height: 5.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: 12.w,
                      vertical: 10.h,
                    ),
                    decoration: BoxDecoration(
                      color: TruAgainUI.surfaceSoft,
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(color: TruAgainUI.border),
                    ),
                    child: SelectableText(
                      widget.comment.comment,
                      style: TextStyle(
                        fontSize: 13.5.sp,
                        color: TruAgainUI.textBody,
                        height: 1.4,
                      ),
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      _CommentActionPill(
                        icon: isLiked
                            ? Icons.thumb_up_rounded
                            : Icons.thumb_up_outlined,
                        label: 'Like',
                        count: likeCount > 0 ? likeCount : null,
                        isActive: isLiked,
                        onTap: () {
                          setState(() {
                            _optimisticLiked = !isLiked;
                            _likeDelta = !isLiked
                                ? (serverLiked ? 0 : 1)
                                : (serverLiked ? -1 : 0);
                          });
                          widget.controller.toggleLikeComment(
                            widget.postId,
                            widget.comment.id,
                          );
                        },
                      ),
                      SizedBox(width: 8.w),
                      _CommentActionPill(
                        icon: _showReplies
                            ? Icons.chat_bubble_rounded
                            : Icons.chat_bubble_outline_rounded,
                        label: widget.comment.replies.length > 1
                            ? 'Replies'
                            : 'Reply',
                        count: widget.comment.replies.isNotEmpty
                            ? widget.comment.replies.length
                            : null,
                        isActive: _showReplies,
                        onTap: () {
                          setState(() => _showReplies = !_showReplies);
                          if (_showReplies) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) _replyFocusNode.requestFocus();
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        if (_showReplies) ...[
          SizedBox(height: 10.h),
          Padding(
            padding: EdgeInsets.only(left: 44.w),
            child: Container(
              padding: EdgeInsets.only(left: 12.w),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: TruAgainUI.borderStrong, width: 2),
                ),
              ),
              child: Column(
                children: [
                  ...widget.comment.replies.map((reply) {
                    return ReplyWidget(
                      postId: widget.postId,
                      parentCommentId: widget.comment.id,
                      reply: reply,
                      controller: widget.controller,
                    );
                  }),
                  SizedBox(height: 6.h),
                  _ComposerPillField(
                    controller: _replyController,
                    focusNode: _replyFocusNode,
                    hintText: 'Write a reply...',
                    compact: true,
                    fillColor: Colors.white,
                    onSend: () {
                      final replyText = _replyController.text.trim();
                      if (replyText.isEmpty) return;
                      widget.controller.addReply(
                        widget.postId,
                        widget.comment.id,
                        replyText,
                      );
                      _replyController.clear();
                      FocusScope.of(context).unfocus();
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ComposerPillField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hintText;
  final VoidCallback onSend;
  final bool compact;
  final Color fillColor;

  const _ComposerPillField({
    required this.controller,
    required this.hintText,
    required this.onSend,
    this.focusNode,
    this.compact = false,
    this.fillColor = TruAgainUI.mutedSurface,
  });

  @override
  Widget build(BuildContext context) {
    final double buttonSize = compact ? 30.w : 34.w;

    return Container(
      padding: EdgeInsets.fromLTRB(
        compact ? 12.w : 14.w,
        compact ? 2.h : 3.h,
        4.w,
        compact ? 2.h : 3.h,
      ),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(compact ? 20.r : 24.r),
        border: Border.all(color: TruAgainUI.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              minLines: 1,
              maxLines: compact ? 3 : 4,
              textInputAction: TextInputAction.send,
              style: TextStyle(
                fontSize: compact ? 12.5.sp : 13.5.sp,
                color: TruAgainUI.textPrimary,
              ),
              onSubmitted: (_) {
                if (controller.text.trim().isNotEmpty) onSend();
              },
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: TextStyle(
                  fontSize: compact ? 12.5.sp : 13.5.sp,
                  color: TruAgainUI.hint,
                ),
                filled: false,
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                contentPadding:
                    EdgeInsets.symmetric(vertical: compact ? 7.h : 9.h),
              ),
            ),
          ),
          SizedBox(width: 6.w),
          Padding(
            padding: EdgeInsets.only(bottom: compact ? 1.h : 1.5.h),
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (_, value, __) {
                final bool canSend = value.text.trim().isNotEmpty;
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: canSend ? onSend : null,
                    customBorder: const CircleBorder(),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      width: buttonSize,
                      height: buttonSize,
                      decoration: BoxDecoration(
                        color: canSend
                            ? AppColors.confidenceBlue
                            : const Color(0xFFCBD5E1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.arrow_upward_rounded,
                        color: Colors.white,
                        size: compact ? 16.sp : 18.sp,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class ReplyWidget extends StatefulWidget {
  final String postId;
  final String parentCommentId;
  final CommentModel reply;
  final PostsContoller controller;

  const ReplyWidget({
    super.key,
    required this.postId,
    required this.parentCommentId,
    required this.reply,
    required this.controller,
  });

  @override
  State<ReplyWidget> createState() => _ReplyWidgetState();
}

class _ReplyWidgetState extends State<ReplyWidget> {
  bool? _optimisticLiked;
  int _likeDelta = 0;

  @override
  void didUpdateWidget(covariant ReplyWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reply.likes.length != widget.reply.likes.length) {
      _optimisticLiked = null;
      _likeDelta = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ??
        widget.controller.currentUser.value?.id;
    final bool serverLiked = uid != null && widget.reply.likes.contains(uid);
    final bool isLiked = _optimisticLiked ?? serverLiked;
    final int likeCount =
        (widget.reply.likes.length + _likeDelta).clamp(0, 999999);

    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.all(10.w),
      decoration: BoxDecoration(
        color: TruAgainUI.surfaceSoft,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: TruAgainUI.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TruAgainUserAvatar(
            imageUrl: widget.reply.userAvatar,
            name: widget.reply.userName,
            radius: 14,
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.reply.userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5.sp,
                          color: TruAgainUI.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      timeago.format(widget.reply.createdAt.toDate()),
                      style: TextStyle(
                        color: TruAgainUI.textSecondary,
                        fontSize: 10.5.sp,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 4.h),
                Text(
                  widget.reply.comment,
                  style: TextStyle(
                    fontSize: 12.5.sp,
                    color: TruAgainUI.textBody,
                    height: 1.35,
                  ),
                ),
                SizedBox(height: 8.h),
                _CommentActionPill(
                  icon: isLiked
                      ? Icons.thumb_up_rounded
                      : Icons.thumb_up_outlined,
                  label: 'Like',
                  count: likeCount > 0 ? likeCount : null,
                  isActive: isLiked,
                  compact: true,
                  onTap: () {
                    setState(() {
                      _optimisticLiked = !isLiked;
                      _likeDelta = !isLiked
                          ? (serverLiked ? 0 : 1)
                          : (serverLiked ? -1 : 0);
                    });
                    widget.controller.toggleLikeReply(
                      widget.postId,
                      widget.parentCommentId,
                      widget.reply.id,
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final int? count;
  final bool isActive;
  final bool compact;
  final VoidCallback onTap;

  const _CommentActionPill({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
    this.count,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    const activeColor = AppColors.confidenceBlue;
    final fgColor = isActive ? activeColor : TruAgainUI.textSecondary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999.r),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8.5.w : 10.w,
            vertical: compact ? 4.h : 5.h,
          ),
          decoration: BoxDecoration(
            color: isActive ? TruAgainUI.blueBg : Colors.white,
            borderRadius: BorderRadius.circular(999.r),
            border: Border.all(
              color: isActive
                  ? activeColor.withValues(alpha: 0.35)
                  : TruAgainUI.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: compact ? 12.5.sp : 13.5.sp,
                color: fgColor,
              ),
              SizedBox(width: compact ? 4.w : 5.w),
              Text(
                label,
                style: TextStyle(
                  fontSize: compact ? 11.sp : 12.sp,
                  fontWeight: FontWeight.w600,
                  color: fgColor,
                ),
              ),
              if (count != null) ...[
                SizedBox(width: 5.w),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 5.w : 6.w,
                    vertical: 1.h,
                  ),
                  decoration: BoxDecoration(
                    color: isActive
                        ? activeColor.withValues(alpha: 0.14)
                        : TruAgainUI.mutedSurface,
                    borderRadius: BorderRadius.circular(999.r),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: compact ? 10.sp : 10.5.sp,
                      fontWeight: FontWeight.w700,
                      color: isActive ? activeColor : TruAgainUI.textPrimary,
                    ),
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
