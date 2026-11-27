import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../data/products.dart';
import '../data/video_library.dart';
import 'product_widgets.dart';

/// The picture area of a product. Shows the photo (or a placeholder) and,
/// when [playVideo] is true and the product has a video, plays that video
/// silently on a loop over the photo.
///
/// With no video, [drift] gives the photo a slow zoom so the page feels alive.
class ProductMedia extends StatelessWidget {
  const ProductMedia({
    super.key,
    required this.product,
    required this.scale,
    this.playVideo = false,
    this.drift = false,
    this.alignment = Alignment.center,
  });

  final Product product;
  final double scale;
  final bool playVideo;
  final bool drift;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final video = playVideo ? VideoLibrary.pathFor(product.id) : null;

    Widget photo = ProductImage(
      product: product,
      scale: scale,
      alignment: alignment,
    );
    if (drift && video == null && !MediaQuery.disableAnimationsOf(context)) {
      photo = _SlowZoom(child: photo);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        photo,
        if (video != null) _LoopingVideo(asset: video),
      ],
    );
  }
}

/// Zooms slowly in and out.
class _SlowZoom extends StatefulWidget {
  const _SlowZoom({required this.child});

  final Widget child;

  @override
  State<_SlowZoom> createState() => _SlowZoomState();
}

class _SlowZoomState extends State<_SlowZoom>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) => Transform.scale(
        scale: 1.0 + 0.04 * Curves.easeInOut.transform(_controller.value),
        child: child,
      ),
    );
  }
}

/// A silent, looping video that fades in once it is ready.
class _LoopingVideo extends StatefulWidget {
  const _LoopingVideo({required this.asset});

  final String asset;

  @override
  State<_LoopingVideo> createState() => _LoopingVideoState();
}

class _LoopingVideoState extends State<_LoopingVideo> {
  late final VideoPlayerController _controller =
      VideoPlayerController.asset(
    widget.asset,
    videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
  );
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      await _controller.initialize();
      await _controller.setVolume(0);
      await _controller.setLooping(true);
      await _controller.play();
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      // If the video cannot play, the photo underneath stays visible.
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SizedBox.shrink();
    final size = _controller.value.size;
    return ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: VideoPlayer(_controller),
        ),
      ),
    );
  }
}
