import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:truagain/constants/colors.dart';

/// Reusable cached network image with a subtle neutral placeholder
/// and a crisp crossfade once loaded.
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
  AnimationController? _pulseController;

  AnimationController _ensurePulseController() {
    return _pulseController ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void initState() {
    super.initState();
    final controller = _ensurePulseController();
    if (widget.imageUrl.trim().isNotEmpty) {
      controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant TruAgainNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final controller = _ensurePulseController();
    if (oldWidget.imageUrl != widget.imageUrl) {
      if (widget.imageUrl.trim().isEmpty) {
        controller.stop();
      } else if (!controller.isAnimating) {
        controller.repeat(reverse: true);
      }
    }
  }

  @override
  void dispose() {
    _pulseController?.dispose();
    super.dispose();
  }

  Widget _buildPlaceholder() {
    final controller = _ensurePulseController();
    if (!controller.isAnimating && widget.imageUrl.trim().isNotEmpty) {
      controller.repeat(reverse: true);
    }
    final baseColor = widget.backgroundColor ?? const Color(0xFFF1F5F9);
    final softColor = Color.lerp(baseColor, Colors.white, 0.55) ??
        const Color(0xFFF8FAFC);

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(controller.value);
        return Container(
          width: widget.width,
          height: widget.height,
          color: Color.lerp(baseColor, softColor, t),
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
        fadeInDuration: const Duration(milliseconds: 160),
        fadeInCurve: Curves.easeOut,
        fadeOutDuration: const Duration(milliseconds: 120),
        placeholder: (context, _) => _buildPlaceholder(),
        errorWidget: (context, _, __) => _buildFallback(),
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
