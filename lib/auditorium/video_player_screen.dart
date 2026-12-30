import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:truagain/auditorium/model/intro_video_model.dart';
import 'package:truagain/common/tru_again_ui.dart';
import 'package:truagain/constants/colors.dart';

class VideoPlayerScreen extends StatefulWidget {
  final IntroVideoModel? videoToPlay;
  final bool autoPlay;

  const VideoPlayerScreen({
    super.key,
    this.videoToPlay,
    this.autoPlay = false,
  });

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  List<IntroVideoModel> _videos = [];
  bool _isLoadingVideos = true;
  bool _hasVideoError = false;
  String _errorMessage = '';

  IntroVideoModel? _currentVideo;
  VideoPlayerController? _videoPlayerController;
  ChewieController? _chewieController;
  bool _isVideoPlayerInitialized = false;
  bool _hasVideoPlayerError = false;

  @override
  void initState() {
    super.initState();
    if (widget.videoToPlay != null) {
      _playVideo(widget.videoToPlay!);
    } else {
      _fetchVideosFromFirebase();
    }
  }

  Future<void> _fetchVideosFromFirebase() async {
    try {
      setState(() {
        _isLoadingVideos = true;
        _hasVideoError = false;
      });

      final QuerySnapshot querySnapshot = await FirebaseFirestore.instance
          .collection('intro')
          .orderBy('createdAt', descending: true)
          .get();

      final List<IntroVideoModel> videos = querySnapshot.docs
          .map((doc) => IntroVideoModel.fromFirestore(doc))
          .where((video) => video.videoUrl.isNotEmpty)
          .toList();

      if (!mounted) return;
      setState(() {
        _videos = videos;
        _isLoadingVideos = false;
      });

      if (widget.autoPlay && videos.isNotEmpty) {
        _playVideo(videos.first);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingVideos = false;
        _hasVideoError = true;
        _errorMessage = 'Failed to load videos: $e';
      });
    }
  }

  Future<void> _playVideo(IntroVideoModel video) async {
    try {
      await _disposeControllers();

      setState(() {
        _currentVideo = video;
        _isVideoPlayerInitialized = false;
        _hasVideoPlayerError = false;
      });

      WakelockPlus.enable();

      _videoPlayerController =
          VideoPlayerController.networkUrl(Uri.parse(video.videoUrl));
      await _videoPlayerController!.initialize();

      _chewieController = ChewieController(
        videoPlayerController: _videoPlayerController!,
        autoPlay: true,
        looping: false,
        allowFullScreen: true,
        allowMuting: true,
        allowPlaybackSpeedChanging: true,
        showControlsOnInitialize: true,
        materialProgressColors: ChewieProgressColors(
          playedColor: AppColors.confidenceBlue,
          handleColor: AppColors.confidenceBlue,
          backgroundColor: Colors.grey,
          bufferedColor: Colors.grey.shade300,
        ),
        placeholder: Container(
          color: AppColors.trustNavy,
          child: const Center(
            child: CircularProgressIndicator(color: AppColors.confidenceBlue),
          ),
        ),
        autoInitialize: true,
        errorBuilder: (context, errorMessage) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, color: Colors.red, size: 48),
                const SizedBox(height: 12),
                Text(
                  'Error loading video',
                  style: TextStyle(color: Colors.white, fontSize: 16.sp),
                ),
                const SizedBox(height: 6),
                Text(
                  errorMessage,
                  style: TextStyle(color: Colors.grey, fontSize: 12.sp),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        },
      );

      if (mounted) {
        setState(() => _isVideoPlayerInitialized = true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _hasVideoPlayerError = true);
      }
      debugPrint('Video player error: $e');
    }
  }

  Future<void> _disposeControllers() async {
    _chewieController?.dispose();
    _videoPlayerController?.dispose();
    _chewieController = null;
    _videoPlayerController = null;
    WakelockPlus.disable();
  }

  void _goBackToVideoList() {
    setState(() {
      _currentVideo = null;
      _isVideoPlayerInitialized = false;
      _hasVideoPlayerError = false;
    });
    _disposeControllers();
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TruAgainUI.pageBg,
      appBar: TruAgainAppBar(
        title: 'Introduction Video',
        showBottomDivider: true,
        onBackPressed: () {
          if (_currentVideo != null && !widget.autoPlay) {
            _goBackToVideoList();
          } else {
            Navigator.pop(context);
          }
        },
      ),
      body: Column(
        children: [
          const TruAgainNavyBanner(
            eyebrowIcon: Icons.play_circle_outline_rounded,
            eyebrowText: 'TruAgain Welcome',
            title: 'Introduction Video',
            subtitle:
                'Watch this quick walkthrough to get the most out of your TruAgain membership.',
          ),
          Expanded(
            child: _currentVideo != null
                ? _buildVideoPlayerCard()
                : _buildVideoList(),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoList() {
    if (_isLoadingVideos) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.confidenceBlue),
      );
    }

    if (_hasVideoError) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(20.w),
          child: Container(
            padding: EdgeInsets.all(20.w),
            decoration: TruAgainUI.cardDecoration(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline,
                    color: TruAgainUI.danger, size: 48.sp),
                SizedBox(height: 12.h),
                Text(
                  _errorMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.5.sp),
                ),
                SizedBox(height: 14.h),
                TruAgainPrimaryButton(
                  label: 'Retry',
                  onPressed: _fetchVideosFromFirebase,
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_videos.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(20.w),
          child: Container(
            padding: EdgeInsets.all(24.w),
            decoration: TruAgainUI.cardDecoration(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.video_library_outlined,
                  color: TruAgainUI.hint,
                  size: 48.sp,
                ),
                SizedBox(height: 12.h),
                Text(
                  'No intro videos available yet',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w700,
                    color: TruAgainUI.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.all(16.w),
      itemCount: _videos.length,
      separatorBuilder: (_, __) => SizedBox(height: 10.h),
      itemBuilder: (context, index) {
        final video = _videos[index];
        return InkWell(
          onTap: () => _playVideo(video),
          borderRadius: BorderRadius.circular(14.r),
          child: Container(
            padding: EdgeInsets.all(14.w),
            decoration: TruAgainUI.cardDecoration(radius: 14),
            child: Row(
              children: [
                Container(
                  width: 42.w,
                  height: 42.w,
                  decoration: BoxDecoration(
                    color: TruAgainUI.blueBg,
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: AppColors.confidenceBlue,
                    size: 24.sp,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome Video ${index + 1}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5.sp,
                          color: TruAgainUI.textPrimary,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        'Added ${video.createdAt.day}/${video.createdAt.month}/${video.createdAt.year}',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: TruAgainUI.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: TruAgainUI.hint,
                  size: 22.sp,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildVideoPlayerCard() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(16.w),
      child: Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: TruAgainUI.cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                color: Colors.black,
                child: _hasVideoPlayerError
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: Colors.red,
                              size: 42,
                            ),
                            SizedBox(height: 8.h),
                            Text(
                              'Failed to load video',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14.sp,
                              ),
                            ),
                            SizedBox(height: 10.h),
                            ElevatedButton(
                              onPressed: () => _playVideo(_currentVideo!),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.confidenceBlue,
                                foregroundColor: Colors.white,
                              ),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : _isVideoPlayerInitialized && _chewieController != null
                        ? Chewie(controller: _chewieController!)
                        : const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.confidenceBlue,
                            ),
                          ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(14.w),
              child: Text(
                'Watch this quick walkthrough to get the most out of your TruAgain membership.',
                style: TextStyle(
                  fontSize: 12.5.sp,
                  color: TruAgainUI.textSecondary,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
