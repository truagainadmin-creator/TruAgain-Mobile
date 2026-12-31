import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:truagain/common/tru_again_network_image.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:truagain/admin/controllers/admin_controller.dart';
import 'package:truagain/admin/view_all_users_screen.dart';
import 'package:truagain/admin/widgets/admin_ui_components.dart';
import 'package:truagain/common/custom_loading_indicator.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/frat_houuse/models/post_model.dart';

import 'admin_content_management_screen.dart';

class AdminPostsFeed extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;

  const AdminPostsFeed({
    super.key,
    this.onSelectTab,
  });

  @override
  State<AdminPostsFeed> createState() => _PostsFeedState();
}

class _PostsFeedState extends State<AdminPostsFeed> {
  final AdminController postsController = Get.find<AdminController>();
  late final Stream<List<PostModel>> _postsStream =
      postsController.getPostsStream();
  int _selectedFilter = 0; // 0 = Posts, 1 = Media

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdminDesign.pageBg,
      appBar: const TruAgainAdminTopBar(),
      endDrawer: TruAgainAdminDrawer(
        activeTabIndex: 2,
        onSelectTab: widget.onSelectTab,
        onManageContent: () {
          Get.to(() => const AdminContentManagementScreen());
        },
        onViewAllUsers: () {
          Get.to(() => const ViewAllUsersScreen());
        },
      ),
      body: Column(
        children: [
          const TruAgainAdminHeroBanner(
            eyebrowIcon: Icons.verified_user_outlined,
            eyebrowText: 'TruAgain Moderation',
            title: 'Posts for Approval',
            subtitle:
                'Review, approve, or remove community text posts and uploaded media.',
          ),
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 10.h),
            child: TruAgainSegmentedTabs(
              labels: const ['Posts', 'Media'],
              selectedIndex: _selectedFilter,
              onSelected: (index) => setState(() => _selectedFilter = index),
            ),
          ),
          const Divider(height: 1, color: AdminDesign.cardBorder),
          Expanded(
            child: StreamBuilder<List<PostModel>>(
              stream: _postsStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    snapshot.data == null) {
                  return Center(
                    child: CustomLoadingIndicator(size: 25.w),
                  );
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Error loading posts: ${snapshot.error}',
                      style: const TextStyle(color: TruAgainUI.danger),
                    ),
                  );
                }

                // Reported posts first. Each part keeps its newest-first order.
                final newestPosts = snapshot.data ?? [];
                final allPosts = [
                  ...newestPosts.where((post) => post.isReported),
                  ...newestPosts.where((post) => !post.isReported),
                ];
                final posts = _selectedFilter == 0
                    ? allPosts
                    : allPosts
                        .where((p) => p.mediaAttachments.isNotEmpty)
                        .toList();

                if (posts.isEmpty) {
                  return Padding(
                    padding: EdgeInsets.all(16.w),
                    child: Center(
                      child: TruAgainAdminEmptyState(
                        icon: _selectedFilter == 0
                            ? Icons.forum_outlined
                            : Icons.perm_media_outlined,
                        title: _selectedFilter == 0
                            ? 'No Posts to Review'
                            : 'No Media Posts',
                        subtitle: _selectedFilter == 0
                            ? 'Member community posts submitted for moderation will appear here.'
                            : 'Posts containing images, videos, or documents will appear here.',
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
                  itemCount: posts.length,
                  separatorBuilder: (_, __) => SizedBox(height: 12.h),
                  itemBuilder: (context, index) {
                    return ActivityPost(postModel: posts[index]);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class ActivityPost extends StatefulWidget {
  const ActivityPost({super.key, required this.postModel});
  final PostModel postModel;

  @override
  State<ActivityPost> createState() => _ActivityPostState();
}

class _ActivityPostState extends State<ActivityPost> {
  final AdminController adminController = Get.find<AdminController>();
  bool _isUpdating = false;

  @override
  void initState() {
    log('status =======${widget.postModel.status}');
    super.initState();
  }

  Future<void> _updateStatus(PostStatus newStatus) async {
    setState(() => _isUpdating = true);
    final ok =
        await adminController.updatePostStatus(widget.postModel.id, newStatus);
    if (!mounted) return;
    setState(() => _isUpdating = false);
    showAdminSnack(
      context,
      ok
          ? 'Post marked as ${newStatus.name}.'
          : 'Failed to update post status.',
      isSuccess: ok,
      isError: !ok,
    );
  }

  void _showPostDetailsModal() {
    final formattedDate =
        DateFormat('dd MMM yyyy').format(widget.postModel.createdAt.toDate());
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (sheetCtx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.92,
        builder: (_, scrollController) => Column(
          children: [
            TruAgainModalHeader(
              eyebrowIcon: Icons.article_outlined,
              eyebrowText: 'Community Moderation',
              title: 'Post Details',
              subtitle: 'Posted $formattedDate',
              onClose: () => Navigator.pop(sheetCtx),
            ),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: EdgeInsets.all(16.w),
                children: [
                  Container(
                    padding: EdgeInsets.all(14.w),
                    decoration: AdminDesign.cardDecoration(radius: 12),
                    child: Row(
                      children: [
                        TruAgainUserAvatar(
                          imageUrl: widget.postModel.userAvatar,
                          name: widget.postModel.userName,
                          radius: 20,
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.postModel.userName,
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.w700,
                                  color: AdminDesign.navy,
                                ),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                'Status: ${widget.postModel.status.name.capitalizeFirst ?? widget.postModel.status.name}',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: AdminDesign.mutedText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 12.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(16.w),
                    decoration: AdminDesign.cardDecoration(radius: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.postModel.content.trim().isNotEmpty)
                          Text(
                            widget.postModel.content.trim(),
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: AdminDesign.navy,
                              height: 1.5,
                            ),
                          ),
                        if (widget.postModel.mediaAttachments.isNotEmpty) ...[
                          if (widget.postModel.content.trim().isNotEmpty)
                            SizedBox(height: 14.h),
                          _buildMediaAttachments(
                            widget.postModel.mediaAttachments,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 14.h),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AdminDesign.cardBorder)),
              ),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: 42.h,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(sheetCtx),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AdminDesign.navy,
                      side: const BorderSide(color: AdminDesign.cardBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                    ),
                    child: const Text('Close'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeletePost() {
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TruAgainModalHeader(
              eyebrowIcon: Icons.warning_amber_rounded,
              eyebrowText: 'TruAgain Moderation',
              title: 'Delete Post',
              subtitle: widget.postModel.userName,
              onClose: () => Navigator.pop(dialogContext),
            ),
            Padding(
              padding: EdgeInsets.all(18.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Remove this post by ${widget.postModel.userName}? This action cannot be undone.',
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      color: AdminDesign.slateText,
                      height: 1.4,
                    ),
                  ),
                  SizedBox(height: 18.h),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(dialogContext),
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
                      SizedBox(width: 10.w),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {
                            Navigator.pop(dialogContext);
                            final ok = await adminController
                                .deletePost(widget.postModel.id);
                            if (mounted) {
                              showAdminSnack(
                                context,
                                ok ? 'Post deleted.' : 'Failed to delete post.',
                                isSuccess: ok,
                                isError: !ok,
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: TruAgainUI.danger,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                          ),
                          child: const Text('Delete'),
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

  @override
  Widget build(BuildContext context) {
    final content = widget.postModel.content.trim();
    final isLongContent = content.length > 170;
    final displayContent =
        isLongContent ? '${content.substring(0, 170)}...' : content;

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: AdminDesign.cardDecoration(radius: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TruAgainUserAvatar(
                imageUrl: widget.postModel.userAvatar,
                name: widget.postModel.userName,
                radius: 20,
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  widget.postModel.userName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15.sp,
                    color: AdminDesign.navy,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Delete post',
                onPressed: _confirmDeletePost,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 19.sp,
                  color: AdminDesign.mutedText,
                ),
              ),
            ],
          ),
          if (widget.postModel.isReported) ...[
            SizedBox(height: 10.h),
            TruAgainStatusBadge.rejected(label: _reportLabel),
          ],
          if (content.isNotEmpty) ...[
            SizedBox(height: 10.h),
            Text(
              displayContent,
              style: TextStyle(
                fontSize: 13.5.sp,
                color: AdminDesign.navy,
                height: 1.48,
              ),
            ),
            if (isLongContent) ...[
              SizedBox(height: 6.h),
              InkWell(
                onTap: _showPostDetailsModal,
                borderRadius: BorderRadius.circular(6.r),
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 2.h),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Read More',
                        style: TextStyle(
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.w600,
                          color: AdminDesign.blue,
                        ),
                      ),
                      SizedBox(width: 4.w),
                      Icon(
                        Icons.open_in_new_rounded,
                        size: 14.sp,
                        color: AdminDesign.blue,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
          if (widget.postModel.mediaAttachments.isNotEmpty) ...[
            SizedBox(height: 12.h),
            _buildMediaAttachments(widget.postModel.mediaAttachments),
          ],
          SizedBox(height: 12.h),
          const Divider(height: 1, color: AdminDesign.mutedSurface),
          SizedBox(height: 10.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 14.sp,
                    color: AdminDesign.mutedText,
                  ),
                  SizedBox(width: 6.w),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Posted on:',
                        style: TextStyle(
                          fontSize: 10.5.sp,
                          color: AdminDesign.mutedText,
                        ),
                      ),
                      Text(
                        DateFormat('dd MMM yyyy')
                            .format(widget.postModel.createdAt.toDate()),
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                          color: AdminDesign.slateText,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              _buildModerationAction(),
            ],
          ),
        ],
      ),
    );
  }

  String get _reportLabel {
    final post = widget.postModel;
    // Posts hidden by older app versions can have no count.
    final count = post.reportCount > 0 ? post.reportCount : 1;
    return 'Reported by $count ${count == 1 ? 'member' : 'members'}'
        '${post.status == PostStatus.flagged ? ', hidden' : ''}';
  }

  Widget _buildModerationAction() {
    if (_isUpdating) {
      return SizedBox(
        width: 22.w,
        height: 22.w,
        child: const CircularProgressIndicator(strokeWidth: 2.2),
      );
    }

    if (widget.postModel.isReported) return _buildReviewButtons();

    switch (widget.postModel.status) {
      case PostStatus.approved:
        return Container(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 7.h),
          decoration: BoxDecoration(
            color: AdminDesign.approvedPillGreen,
            borderRadius: BorderRadius.circular(999.r),
          ),
          child: Text(
            'Approved',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: Colors.white,
              fontSize: 12.5.sp,
            ),
          ),
        );
      case PostStatus.rejected:
        return TruAgainStatusBadge.rejected(label: 'Rejected');
      case PostStatus.flagged:
      case PostStatus.pending:
        return _buildReviewButtons();
    }
  }

  Widget _buildReviewButtons() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton(
          onPressed: () => _updateStatus(PostStatus.rejected),
          style: OutlinedButton.styleFrom(
            foregroundColor: TruAgainUI.danger,
            backgroundColor: TruAgainUI.dangerBg,
            side: const BorderSide(color: Color(0xFFFECACA)),
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
            minimumSize: Size.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8.r),
            ),
          ),
          child: Text(
            'Reject',
            style: TextStyle(
              fontSize: 12.5.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        SizedBox(width: 8.w),
        ElevatedButton(
          onPressed: () => _updateStatus(PostStatus.approved),
          style: ElevatedButton.styleFrom(
            backgroundColor: AdminDesign.blue,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 7.h),
            minimumSize: Size.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8.r),
            ),
          ),
          child: Text(
            'Approve',
            style: TextStyle(
              fontSize: 12.5.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMediaAttachments(List<MediaAttachment> attachments) {
    if (attachments.isEmpty) return const SizedBox();

    return Container(
      constraints: const BoxConstraints(maxHeight: 240),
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
          height: 200.h,
          fit: BoxFit.cover,
          borderRadius: BorderRadius.circular(12.r),
          backgroundColor: AdminDesign.mutedSurface,
          errorWidget: Container(
            width: double.infinity,
            height: 200.h,
            color: AdminDesign.mutedSurface,
            child: Icon(
              Icons.broken_image_outlined,
              color: AdminDesign.mutedText,
              size: 34.sp,
            ),
          ),
        );
      case MediaType.video:
        return Container(
          width: double.infinity,
          height: 190.h,
          decoration: BoxDecoration(
            color: AdminDesign.navy,
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                padding: EdgeInsets.all(14.w),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 36,
                ),
              ),
              Positioned(
                bottom: 10.h,
                right: 10.w,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(999.r),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.videocam_outlined,
                          color: Colors.white, size: 13),
                      SizedBox(width: 4),
                      Text(
                        'Video',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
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
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            color: AdminDesign.pageBg,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: AdminDesign.cardBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 40.w,
                height: 40.w,
                decoration: BoxDecoration(
                  color: AdminDesign.blueBg,
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(
                  Icons.description_outlined,
                  color: AdminDesign.blue,
                  size: 22.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      attachment.fileName,
                      style: TextStyle(
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.w600,
                        color: AdminDesign.navy,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (attachment.fileSize != null) ...[
                      SizedBox(height: 2.h),
                      Text(
                        _formatFileSize(attachment.fileSize!),
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: AdminDesign.mutedText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                Icons.download_outlined,
                color: AdminDesign.blue,
                size: 20.sp,
              ),
            ],
          ),
        );
    }
  }

  Widget _buildMultipleMediaAttachments(List<MediaAttachment> attachments) {
    return SizedBox(
      height: 120.h,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: attachments.length,
        itemBuilder: (context, index) {
          return Container(
            width: 108.w,
            margin: EdgeInsets.only(right: 8.w),
            child: _buildMiniMediaAttachment(attachments[index]),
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
          width: 108.w,
          height: 120.h,
          fit: BoxFit.cover,
          borderRadius: BorderRadius.circular(10.r),
          backgroundColor: AdminDesign.mutedSurface,
        );
      case MediaType.video:
        return Container(
          decoration: BoxDecoration(
            color: AdminDesign.navy,
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: const Center(
            child: Icon(
              Icons.play_arrow_rounded,
              color: Colors.white,
              size: 32,
            ),
          ),
        );
      case MediaType.document:
        return Container(
          padding: EdgeInsets.all(8.w),
          decoration: BoxDecoration(
            color: AdminDesign.pageBg,
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(color: AdminDesign.cardBorder),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.description_outlined,
                color: AdminDesign.blue,
                size: 28.sp,
              ),
              SizedBox(height: 6.h),
              Text(
                attachment.fileName,
                style: TextStyle(
                  fontSize: 10.5.sp,
                  color: AdminDesign.navy,
                ),
                maxLines: 2,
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
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}
