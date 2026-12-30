import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:truagain/constants/colors.dart';

/// Reusable cached network image with an animated shimmer placeholder
/// and a smooth blur-to-sharp entrance transition once loaded.
class TruAgainNetworkImage extends StatefulWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Color? backgroundColor;
  final Widget? errorWidget;
  final Alignment alignment;
  final int? memCacheWidth;

  const TruAgainNetworkImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.backgroundColor,
    this.errorWidget,
    this.alignment = Alignment.center,
    this.memCacheWidth,
  });

  @override
  State<TruAgainNetworkImage> createState() => _TruAgainNetworkImageState();
}

class _TruAgainNetworkImageState extends State<TruAgainNetworkImage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerController;
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    if (widget.imageUrl.trim().isNotEmpty) {
      _shimmerController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant TruAgainNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _isLoaded = false;
      if (widget.imageUrl.trim().isEmpty) {
        _shimmerController.stop();
      } else if (!_shimmerController.isAnimating) {
        _shimmerController.repeat();
      }
    }
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  Widget _buildShimmerBox() {
    final baseColor =
        widget.backgroundColor ?? AppColors.trustNavy.withValues(alpha: 0.06);
    final highlightColor = AppColors.confidenceBlue.withValues(alpha: 0.14);

    return AnimatedBuilder(
      animation: _shimmerController,
      builder: (context, _) {
        final slide = _shimmerController.value * 2 - 1;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: baseColor,
            gradient: LinearGradient(
              begin: Alignment(-1.2 + slide, -0.3),
              end: Alignment(1.2 + slide, 0.3),
              colors: [
                baseColor,
                highlightColor,
                baseColor,
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFallback() {
    return widget.errorWidget ??
        Container(
          width: widget.width,
          height: widget.height,
          color: widget.backgroundColor ??
              AppColors.trustNavy.withValues(alpha: 0.06),
          alignment: Alignment.center,
          child: Icon(
            Icons.broken_image_outlined,
            color: AppColors.neutralText.withValues(alpha: 0.55),
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final trimmedUrl = widget.imageUrl.trim();
    Widget content;

    if (trimmedUrl.isEmpty) {
      content = _buildFallback();
    } else {
      content = CachedNetworkImage(
        imageUrl: trimmedUrl,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        alignment: widget.alignment,
        memCacheWidth: widget.memCacheWidth,
        fadeInDuration: const Duration(milliseconds: 280),
        fadeOutDuration: const Duration(milliseconds: 160),
        placeholder: (context, _) => _buildShimmerBox(),
        errorWidget: (context, _, __) => _buildFallback(),
        imageBuilder: (context, imageProvider) {
          if (!_isLoaded) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_isLoaded) {
                _shimmerController.stop();
                setState(() => _isLoaded = true);
              }
            });
          }

          return TweenAnimationBuilder<double>(
            tween: Tween<double>(
              begin: _isLoaded ? 0.0 : 8.0,
              end: _isLoaded ? 0.0 : 4.0,
            ),
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOut,
            builder: (context, blurSigma, child) {
              if (blurSigma <= 0.05) return child!;
              return ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: blurSigma,
                  sigmaY: blurSigma,
                  tileMode: TileMode.clamp,
                ),
                child: child,
              );
            },
            child: Image(
              image: imageProvider,
              width: widget.width,
              height: widget.height,
              fit: widget.fit,
              alignment: widget.alignment,
            ),
          );
        },
      );
    }

    if (widget.borderRadius != null) {
      return ClipRRect(
        borderRadius: widget.borderRadius!,
        child: content,
      );
    }
    return content;
  }
}
