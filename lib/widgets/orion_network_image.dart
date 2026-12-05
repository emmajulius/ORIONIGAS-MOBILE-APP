import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Disk + memory cached network image with soft placeholder and decode sizing.
class OrionNetworkImage extends StatelessWidget {
  final String? url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final IconData placeholderIcon;
  final double placeholderIconSize;
  final Color? placeholderIconColor;
  final int? memCacheWidth;
  final int? memCacheHeight;

  const OrionNetworkImage({
    super.key,
    required this.url,
    this.fit = BoxFit.contain,
    this.width,
    this.height,
    this.borderRadius,
    this.placeholderIcon = Icons.propane_tank_outlined,
    this.placeholderIconSize = 40,
    this.placeholderIconColor,
    this.memCacheWidth,
    this.memCacheHeight,
  });

  static Future<void> prefetch(BuildContext context, Iterable<String?> urls) async {
    final unique = <String>{};
    for (final url in urls) {
      if (url == null || url.isEmpty) continue;
      unique.add(url);
    }
    if (unique.isEmpty || !context.mounted) return;

    // Warm a limited batch so the grid paints quickly without flooding the network.
    final batch = unique.take(12).toList();
    await Future.wait(
      batch.map((url) => precacheImage(CachedNetworkImageProvider(url), context)),
      eagerError: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final iconColor = placeholderIconColor ?? AppColors.primary.withOpacity(0.75);
    final fallback = Center(
      child: Icon(placeholderIcon, color: iconColor, size: placeholderIconSize),
    );

    if (url == null || url!.isEmpty) {
      return SizedBox(width: width, height: height, child: fallback);
    }

    // Decode near display size so large product photos don't choke the UI thread.
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cacheW = memCacheWidth ?? (width != null ? (width! * dpr).round() : 480);
    final cacheH = memCacheHeight ?? (height != null ? (height! * dpr).round() : 480);

    Widget image = CachedNetworkImage(
      imageUrl: url!,
      width: width,
      height: height,
      fit: fit,
      fadeInDuration: const Duration(milliseconds: 180),
      fadeOutDuration: const Duration(milliseconds: 120),
      memCacheWidth: cacheW > 0 ? cacheW : null,
      memCacheHeight: cacheH > 0 ? cacheH : null,
      placeholder: (_, __) => _ShimmerPlaceholder(
        width: width,
        height: height,
        child: Icon(placeholderIcon, color: iconColor.withOpacity(0.45), size: placeholderIconSize * 0.85),
      ),
      errorWidget: (_, __, ___) => fallback,
    );

    if (borderRadius != null) {
      image = ClipRRect(borderRadius: borderRadius!, child: image);
    }
    return image;
  }
}

class _ShimmerPlaceholder extends StatefulWidget {
  final double? width;
  final double? height;
  final Widget child;

  const _ShimmerPlaceholder({this.width, this.height, required this.child});

  @override
  State<_ShimmerPlaceholder> createState() => _ShimmerPlaceholderState();
}

class _ShimmerPlaceholderState extends State<_ShimmerPlaceholder> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-1.2 + 2.4 * _controller.value, 0),
              end: Alignment(-0.2 + 2.4 * _controller.value, 0),
              colors: const [
                AppColors.primaryWash,
                Color(0xFFE8F5EE),
                AppColors.primaryWash,
              ],
            ),
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
