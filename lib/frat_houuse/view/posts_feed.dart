import 'dart:developer';

import 'package:truagain/common/tru_again_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:truagain/auth/model/User_model.dart';

import '../../common/custom_loading_indicator.dart';
import '../../common/subscription_required_dialog.dart';
import '../../admin/widgets/admin_ui_components.dart' show TruAgainUserAvatar;
import '../../common/tru_again_ui.dart';
import '../../constants/colors.dart';
import '../../profile/controller/profile_controller.dart';
import '../controller/frat_house_controller.dart';
import '../models/post_model.dart';
import 'create_post.dart';
import 'post_details.dart';
import '../controller/moderation_controller.dart';
import 'report_dialog.dart';

class PostsFeed extends StatefulWidget {
  final isAutomaticallyImplyLeading;
  const PostsFeed({super.key, this.isAutomaticallyImplyLeading = false});

  @override
  State<PostsFeed> createState() => _PostsFeedState();
}

class _PostsFeedState extends State<PostsFeed> {
  final PostsContoller postsController = Get.find<PostsContoller>();
  late final Stream<List<PostModel>> _postsStream;
  late final Stream<List<UserModel>>? _usersStream;

  @override
  void initState() {
    super.initState();
    _postsStream = postsController.getPostsStream(approvedOnly: true);
    _usersStream = postsController.getUsersStream();
  }

  void _openCreatePost() {
    final user = postsController.currentUser.value ??
        (Get.isRegistered<ProfileController>()
            ? Get.find<ProfileController>().userModel.value
            : null);
    final bool hasAccess = user != null &&
        ((user.isSubscribed && user.isSubscribedWithCourses) ||
            user.hasFreeTrial == true);
    if (!hasAccess) {
      showSubscriptionRequiredDialog(context);
      return;
    }
    Get.to(() => const CreatePost());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: TruAgainAppBar(
        showBackButton: widget.isAutomaticallyImplyLeading == true,
        title: 'The Frat House',
        backgroundColor: Colors.white,
      ),
      body: StreamBuilder<List<PostModel>>(
        stream: _postsStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Error loading posts',
                style: TextStyle(color: TruAgainUI.textSecondary),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: CustomLoadingIndicator(size: 25.w),
            );
          }

          final List<PostModel> approvedPosts = (snapshot.data ?? [])
              .where((p) => p.status == PostStatus.approved)
              .toList();
          final currentUser = postsController.currentUser.value;

          return StreamBuilder<List<UserModel>>(
            stream: _usersStream,
            builder: (context, usersSnapshot) {
              final List<UserModel> users0 = (usersSnapshot.data ?? [])
                  .where((u) => u.id.isNotEmpty)
                  .toList();
              final Map<String, UserModel> usersById = {
                for (final u in users0) u.id: u,
              };

              final currentUserId = FirebaseAuth.instance.currentUser?.uid;
              final displayUsers = users0
                  .where((u) => u.id != currentUserId && !u.isHiddenFromMembers)
                  .toList();

              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Navy Frat House Banner (matches TruAgain customer web)
                        Padding(
                          padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 0),
                          child: TruAgainNavyBanner(
                            eyebrowIcon: Icons.auto_awesome_rounded,
                            eyebrowText: 'TRUAGAIN COMMUNITY',
                            title: 'The Frat House',
                            subtitle:
                                'Share wins, credit strategies, and peer support to rise with confidence.',
                            bottomContent: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8.w,
                                  runSpacing: 6.h,
                                  children: [
                                    _BannerStatPill(
                                      icon: Icons.people_outline_rounded,
                                      label: '${displayUsers.length} Members',
                                    ),
                                    _BannerStatPill(
                                      icon: Icons.forum_outlined,
                                      label: '${approvedPosts.length} Posts',
                                    ),
                                    Obx(() {
                                      final me = Get.find<PostsContoller>()
                                          .currentUser
                                          .value;
                                      return _BannerStatPill(
                                        icon: Icons.group_add_outlined,
                                        label:
                                            '${me?.followers.length ?? 0} Followers',
                                      );
                                    }),
                                    Obx(() {
                                      final me = Get.find<PostsContoller>()
                                          .currentUser
                                          .value;
                                      return _BannerStatPill(
                                        icon: Icons.person_add_alt_1_outlined,
                                        label:
                                            '${me?.following.length ?? 0} Following',
                                      );
                                    }),
                                  ],
                                ),
                                SizedBox(height: 12.h),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        onPressed: _openCreatePost,
                                        icon: Icon(
                                          Icons.add_circle_outline_rounded,
                                          size: 16.sp,
                                        ),
                                        label: Text(
                                          'Create Post',
                                          style: TextStyle(
                                            fontSize: 13.sp,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          elevation: 0,
                                          backgroundColor:
                                              AppColors.primaryButtonColor,
                                          foregroundColor: Colors.white,
                                          padding: EdgeInsets.symmetric(
                                            vertical: 10.h,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10.r),
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 10.w),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _openCreatePost,
                                        icon: Icon(
                                          Icons.photo_library_outlined,
                                          size: 16.sp,
                                        ),
                                        label: Text(
                                          'Add Media',
                                          style: TextStyle(
                                            fontSize: 13.sp,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.white,
                                          backgroundColor: Colors.white
                                              .withValues(alpha: 0.08),
                                          side: BorderSide(
                                            color: Colors.white
                                                .withValues(alpha: 0.2),
                                          ),
                                          padding: EdgeInsets.symmetric(
                                            vertical: 10.h,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10.r),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Quick Composer Card
                        Padding(
                          padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 0),
                          child: InkWell(
                            onTap: _openCreatePost,
                            borderRadius: BorderRadius.circular(14.r),
                            child: Container(
                              width: double.infinity,
                              padding: EdgeInsets.all(14.w),
                              decoration: TruAgainUI.cardDecoration(),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      TruAgainUserAvatar(
                                        imageUrl: currentUser?.userAvatar,
                                        name: currentUser?.displayName ?? 'You',
                                        radius: 20,
                                      ),
                                      SizedBox(width: 10.w),
                                      Expanded(
                                        child: Container(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 14.w,
                                            vertical: 11.h,
                                          ),
                                          decoration: BoxDecoration(
                                            color: TruAgainUI.mutedSurface,
                                            borderRadius:
                                                BorderRadius.circular(20.r),
                                          ),
                                          child: Text(
                                            'Share a win, tip, or question with the community...',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5.sp,
                                              color: TruAgainUI.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: 12.h),
                                  Divider(height: 1, color: TruAgainUI.border),
                                  SizedBox(height: 10.h),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.image_outlined,
                                            size: 18.sp,
                                            color: TruAgainUI.textSecondary,
                                          ),
                                          SizedBox(width: 6.w),
                                          Text(
                                            'Photo / Video',
                                            style: TextStyle(
                                              fontSize: 12.5.sp,
                                              fontWeight: FontWeight.w600,
                                              color: TruAgainUI.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Container(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 14.w,
                                          vertical: 7.h,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryButtonColor,
                                          borderRadius:
                                              BorderRadius.circular(10.r),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.add_circle_outline_rounded,
                                              size: 15.sp,
                                              color: Colors.white,
                                            ),
                                            SizedBox(width: 5.w),
                                            Text(
                                              'Write Post',
                                              style: TextStyle(
                                                fontSize: 12.sp,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Members Near You
                        if (displayUsers.isNotEmpty) ...[
                          Padding(
                            padding: EdgeInsets.fromLTRB(16.w, 18.h, 16.w, 10.h),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Members Near You',
                                    style: TextStyle(
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.w800,
                                      color: TruAgainUI.textPrimary,
                                    ),
                                  ),
                                ),
                                TruAgainBadgeChip.blue(
                                  '${displayUsers.length} members',
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: 156.h,
                            width: double.infinity,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: displayUsers.length,
                              padding: EdgeInsets.symmetric(horizontal: 16.w),
                              itemBuilder: (context, index) {
                                final user = displayUsers[index];
                                if (user.id.isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                return _UserCard(user: user);
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16.w, 20.h, 16.w, 8.h),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Recent Activity',
                            style: TextStyle(
                              fontSize: 17.sp,
                              fontWeight: FontWeight.w800,
                              color: TruAgainUI.textPrimary,
                            ),
                          ),
                          Text(
                            'Sorted by Latest',
                            style: TextStyle(
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w600,
                              color: TruAgainUI.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (approvedPosts.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(16.w),
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(24.w),
                          decoration: TruAgainUI.cardDecoration(),
                          child: Column(
                            children: [
                              Icon(
                                Icons.forum_outlined,
                                size: 36.sp,
                                color: AppColors.primaryButtonColor,
                              ),
                              SizedBox(height: 10.h),
                              Text(
                                'No Approved Posts Yet',
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.w700,
                                  color: TruAgainUI.textPrimary,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                'Be the first to share a credit win or question with the community.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.5.sp,
                                  color: TruAgainUI.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: 16.w),
                      sliver: SliverList.builder(
                        itemCount: approvedPosts.length,
                        itemBuilder: (context, index) {
                          final post = approvedPosts[index];
                          return ActivityPost(
                            key: ValueKey(post.id),
                            post: post,
                            usersById: usersById,
                          );
                        },
                      ),
                    ),
                  SliverToBoxAdapter(child: SizedBox(height: 90.h)),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _BannerStatPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _BannerStatPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.sp, color: TruAgainUI.gold),
          SizedBox(width: 5.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class ActivityPost extends StatefulWidget {
  final PostModel post;
  final Map<String, UserModel> usersById;

  const ActivityPost({
    super.key,
    required this.post,
    required this.usersById,
  });

  @override
  State<ActivityPost> createState() => _ActivityPostState();
}

class _ActivityPostState extends State<ActivityPost> {
  final PostsContoller postsController = Get.find<PostsContoller>();

  bool? _optimisticLiked;
  bool? _optimisticDisliked;
  int _likeDelta = 0;
  int _dislikeDelta = 0;

  @override
  void didUpdateWidget(covariant ActivityPost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.post.likes != widget.post.likes ||
        oldWidget.post.dislikes != widget.post.dislikes) {
      _optimisticLiked = null;
      _optimisticDisliked = null;
      _likeDelta = 0;
      _dislikeDelta = 0;
    }
  }

  String? get _currentUid =>
      FirebaseAuth.instance.currentUser?.uid ??
      postsController.currentUser.value?.id;

  bool get _serverLiked {
    final uid = _currentUid;
    return uid != null && widget.post.likes.contains(uid);
  }

  bool get _serverDisliked {
    final uid = _currentUid;
    return uid != null && widget.post.dislikes.contains(uid);
  }

  bool get _isLiked => _optimisticLiked ?? _serverLiked;
  bool get _isDisliked => _optimisticDisliked ?? _serverDisliked;

  int get _likesCount => (widget.post.likes.length + _likeDelta).clamp(0, 999999);
  int get _dislikesCount =>
      (widget.post.dislikes.length + _dislikeDelta).clamp(0, 999999);

  void _handleLikeTap() {
    if (widget.post.id.isEmpty) return;
    final wasLiked = _isLiked;
    final wasDisliked = _isDisliked;
    setState(() {
      if (wasLiked) {
        _optimisticLiked = false;
        _optimisticDisliked = false;
        _likeDelta = _serverLiked ? -1 : 0;
        _dislikeDelta = _serverDisliked ? -1 : 0;
      } else {
        _optimisticLiked = true;
        _optimisticDisliked = false;
        _likeDelta = _serverLiked ? 0 : 1;
        _dislikeDelta = (wasDisliked && _serverDisliked) ? -1 : 0;
      }
    });
    postsController.likePost(widget.post.id);
  }

  void _handleDislikeTap() {
    if (widget.post.id.isEmpty) return;
    final wasLiked = _isLiked;
    final wasDisliked = _isDisliked;
    setState(() {
      if (wasDisliked) {
        _optimisticDisliked = false;
        _optimisticLiked = false;
        _dislikeDelta = _serverDisliked ? -1 : 0;
        _likeDelta = _serverLiked ? -1 : 0;
      } else {
        _optimisticDisliked = true;
        _optimisticLiked = false;
        _dislikeDelta = _serverDisliked ? 0 : 1;
        _likeDelta = (wasLiked && _serverLiked) ? -1 : 0;
      }
    });
    postsController.dislikePost(widget.post.id);
  }

  List<Map<String, String>> _resolveLikers() {
    final uid = _currentUid;
    final List<String> likeIds = List<String>.from(widget.post.likes);
    if (_isLiked && uid != null && !likeIds.contains(uid)) {
      likeIds.insert(0, uid);
    } else if (!_isLiked && uid != null) {
      likeIds.remove(uid);
    }
    if (likeIds.isEmpty) return const [];

    final Map<String, UserModel> byId = widget.usersById;
    final current = postsController.currentUser.value;

    final List<Map<String, String>> result = [];
    for (final id in likeIds.reversed.take(3)) {
      final user =
          byId[id] ?? (current != null && current.id == id ? current : null);
      result.add({
        'name': (user?.displayName.isNotEmpty ?? false)
            ? user!.displayName
            : 'Member',
        'avatar': user?.userAvatar ?? '',
      });
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    // Validate post ID first
    if (widget.post.id.isEmpty) {
      log('ERROR: Empty post ID detected');
      return const SizedBox.shrink();
    }

    final bool isLiked = _isLiked;
    final bool isDisliked = _isDisliked;
    final int likesCount = _likesCount;
    final int dislikesCount = _dislikesCount;
    final List<Map<String, String>> likersInfo = _resolveLikers();

    return GestureDetector(
      onTap: () {
        if (widget.post.id.isNotEmpty) {
          Get.to(() => PostDetails(postId: widget.post.id));
        }
      },
      child: RepaintBoundary(
        child: Card(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14.r),
            side: BorderSide(color: TruAgainUI.border),
          ),
          margin: EdgeInsets.only(bottom: 12.h),
          child: Padding(
            padding: EdgeInsets.all(14.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Post Header
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TruAgainUserAvatar(
                      imageUrl: widget.post.userAvatar,
                      name: widget.post.userName,
                      radius: 22,
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (FirebaseAuth.instance.currentUser?.uid != null &&
                                    FirebaseAuth.instance.currentUser!.uid !=
                                        widget.post.userId)
                                ? widget.post.userName
                                : 'You',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15.sp,
                              color: TruAgainUI.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            'in general',
                            style: TextStyle(
                              color: TruAgainUI.textSecondary,
                              fontSize: 12.sp,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Add popup menu for post options
                    if (FirebaseAuth.instance.currentUser?.uid != null &&
                        FirebaseAuth.instance.currentUser!.uid !=
                            widget.post.userId)
                      PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'report') {
                            showDialog(
                              context: context,
                              builder: (context) => ReportDialog(
                                contentId: widget.post.id,
                                contentType: 'post',
                                reportedUserId: widget.post.userId,
                              ),
                            );
                          } else if (value == 'block') {
                            // Handle block user
                            Get.find<ModerationController>()
                                .blockUser(widget.post.userId);
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem<String>(
                            value: 'report',
                            child: Row(
                              children: [
                                Icon(Icons.flag, color: Colors.orange),
                                SizedBox(width: 8),
                                Text('Report Post'),
                              ],
                            ),
                          ),
                          const PopupMenuItem<String>(
                            value: 'block',
                            child: Row(
                              children: [
                                Icon(Icons.block, color: Colors.red),
                                SizedBox(width: 8),
                                Text('Block User'),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                SizedBox(height: 16.h),
                // Post Content (omit blank spacer when web media post has no caption)
                if (widget.post.content.trim().isNotEmpty) ...[
                  Text(
                    widget.post.content,
                    style: TextStyle(fontSize: 14.sp),
                  ),
                  SizedBox(height: 16.h),
                ],

                // Media Attachments
                if (widget.post.mediaAttachments.isNotEmpty) ...[
                  _buildMediaAttachments(widget.post.mediaAttachments),
                  SizedBox(height: 14.h),
                ],

                // Likers Overview (resolved synchronously, zero flicker)
                if (likesCount > 0 && likersInfo.isNotEmpty) ...[
                  Row(
                    children: [
                      SizedBox(
                        height: 22.h,
                        width: likersInfo.length > 1
                            ? (20.w + (likersInfo.length - 1) * 14.w)
                            : 20.w,
                        child: Stack(
                          children: List.generate(
                            likersInfo.length > 3 ? 3 : likersInfo.length,
                            (index) => Positioned(
                              left: index * 14.w,
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.5.w,
                                  ),
                                ),
                                child: TruAgainUserAvatar(
                                  imageUrl: likersInfo[index]['avatar'],
                                  name: likersInfo[index]['name'] ?? '',
                                  radius: 9,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Flexible(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '$likesCount Like${likesCount == 1 ? '' : 's'} ',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w700,
                                  color: TruAgainUI.textPrimary,
                                ),
                              ),
                              TextSpan(
                                text: 'by ',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: TruAgainUI.textSecondary,
                                ),
                              ),
                              TextSpan(
                                text: likersInfo.first['name']!,
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: TruAgainUI.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (likesCount > 1) ...[
                                TextSpan(
                                  text: ' and ',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: TruAgainUI.textSecondary,
                                  ),
                                ),
                                TextSpan(
                                  text:
                                      '${likesCount - 1} other${likesCount - 1 == 1 ? '' : 's'}',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: TruAgainUI.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12.h),
                ],
                Divider(height: 1, color: TruAgainUI.border),
                SizedBox(height: 10.h),
                // Like, Dislike, and Comment Pills
                Row(
                  children: [
                    _ReactionPill(
                      icon: isLiked
                          ? Icons.thumb_up_rounded
                          : Icons.thumb_up_outlined,
                      count: likesCount,
                      isActive: isLiked,
                      activeBg: TruAgainUI.blueBg,
                      activeColor: AppColors.primaryButtonColor,
                      onTap: _handleLikeTap,
                    ),
                    SizedBox(width: 8.w),
                    _ReactionPill(
                      icon: isDisliked
                          ? Icons.thumb_down_rounded
                          : Icons.thumb_down_outlined,
                      count: dislikesCount,
                      isActive: isDisliked,
                      activeBg: TruAgainUI.dangerBg,
                      activeColor: TruAgainUI.danger,
                      onTap: _handleDislikeTap,
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: () {
                        if (widget.post.id.isNotEmpty) {
                          Get.to(() => PostDetails(postId: widget.post.id));
                        }
                      },
                      borderRadius: BorderRadius.circular(10.r),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.w,
                          vertical: 6.h,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 16.sp,
                              color: TruAgainUI.textSecondary,
                            ),
                            SizedBox(width: 5.w),
                            Text(
                              '${widget.post.comments.length} Comment${widget.post.comments.length == 1 ? '' : 's'}',
                              style: TextStyle(
                                fontSize: 12.sp,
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
              ],
            ),
          ),
        ),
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
          height: 200.h,
          fit: BoxFit.cover,
          memCacheWidth: 800,
          borderRadius: BorderRadius.circular(12.r),
        );
      case MediaType.video:
        return Container(
          width: double.infinity,
          height: 200.h,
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
                  height: 200.h,
                  fit: BoxFit.cover,
                  memCacheWidth: 800,
                  borderRadius: BorderRadius.circular(12.r),
                ),
              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(30.r),
                ),
                child: Icon(
                  Icons.play_arrow,
                  color: Colors.white,
                  size: 40.sp,
                ),
              ),
              Positioned(
                bottom: 8.h,
                right: 8.w,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.videocam, color: Colors.white, size: 12.sp),
                      SizedBox(width: 4.w),
                      Text(
                        'Video',
                        style: TextStyle(color: Colors.white, fontSize: 10.sp),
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
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: Colors.grey[300]!),
          ),
          child: Row(
            children: [
              Icon(
                Icons.description,
                color: AppColors.primaryButtonColor,
                size: 40.sp,
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      attachment.fileName,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (attachment.fileSize != null) ...[
                      SizedBox(height: 4.h),
                      Text(
                        _formatFileSize(attachment.fileSize!),
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                Icons.download,
                color: AppColors.primaryButtonColor,
                size: 20.sp,
              ),
            ],
          ),
        );
    }
  }

  Widget _buildMultipleMediaAttachments(List<MediaAttachment> attachments) {
    return SizedBox(
      height: 150.h,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: attachments.length,
        itemBuilder: (context, index) {
          MediaAttachment attachment = attachments[index];
          return Container(
            width: 120.w,
            margin: EdgeInsets.only(right: 8.w),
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
          width: 120.w,
          height: 150.h,
          fit: BoxFit.cover,
          memCacheWidth: 400,
          borderRadius: BorderRadius.circular(8.r),
        );
      case MediaType.video:
        return Container(
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (attachment.thumbnailUrl != null)
                TruAgainNetworkImage(
                  imageUrl: attachment.thumbnailUrl!,
                  width: 120.w,
                  height: 150.h,
                  fit: BoxFit.cover,
                  memCacheWidth: 400,
                  borderRadius: BorderRadius.circular(8.r),
                ),
              Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: 30.sp,
              ),
            ],
          ),
        );
      case MediaType.document:
        return Container(
          padding: EdgeInsets.all(8.w),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(8.r),
            border: Border.all(color: Colors.grey[300]!),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.description,
                color: AppColors.primaryButtonColor,
                size: 30.sp,
              ),
              SizedBox(height: 8.h),
              Text(
                attachment.fileName,
                style: TextStyle(fontSize: 10.sp),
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
    if (bytes < 1024 * 1024 * 1024)
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}

class _UserCard extends StatefulWidget {
  final UserModel user;

  const _UserCard({super.key, required this.user});

  @override
  State<_UserCard> createState() => _UserCardState();
}

class _UserCardState extends State<_UserCard> {
  final PostsContoller postsController = Get.find<PostsContoller>();

  @override
  Widget build(BuildContext context) {
    final currentUser = postsController.currentUser.value;
    final bool isFollowing =
        currentUser?.following.contains(widget.user.id) ?? false;

    return Container(
      width: 118.w,
      margin: EdgeInsets.only(right: 10.w),
      padding: EdgeInsets.all(10.w),
      decoration: TruAgainUI.cardDecoration(radius: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TruAgainUserAvatar(
            imageUrl: widget.user.userAvatar,
            name: widget.user.displayName,
            radius: 26,
          ),
          SizedBox(height: 8.h),
          Text(
            widget.user.displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5.sp,
              fontWeight: FontWeight.w700,
              color: TruAgainUI.textPrimary,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            '${widget.user.followers.length} ${widget.user.followers.length == 1 ? 'follower' : 'followers'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.sp,
              fontWeight: FontWeight.w500,
              color: TruAgainUI.textSecondary,
            ),
          ),
          SizedBox(height: 8.h),
          SizedBox(
            width: double.infinity,
            height: 30.h,
            child: ElevatedButton(
              onPressed: () {
                try {
                  if (!Get.isRegistered<PostsContoller>()) return;
                  final controller = Get.find<PostsContoller>();
                  if (controller.currentUser.value == null) return;
                  final following = controller.currentUser.value!.following;
                  final currentlyFollowing = following.contains(widget.user.id);
                  controller.toggleFollowUser(
                      widget.user.id, currentlyFollowing);
                  setState(() {});
                } catch (e) {
                  log('ERROR in follow button: $e');
                }
              },
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor: isFollowing
                    ? TruAgainUI.blueBg
                    : AppColors.primaryButtonColor,
                foregroundColor: isFollowing
                    ? AppColors.primaryButtonColor
                    : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                  side: BorderSide(
                    color: isFollowing
                        ? AppColors.primaryButtonColor.withValues(alpha: 0.25)
                        : Colors.transparent,
                  ),
                ),
                padding: EdgeInsets.symmetric(horizontal: 8.w),
              ),
              child: Text(
                isFollowing ? 'Following' : 'Follow',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReactionPill extends StatelessWidget {
  final IconData icon;
  final int count;
  final bool isActive;
  final Color activeBg;
  final Color activeColor;
  final VoidCallback onTap;

  const _ReactionPill({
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
