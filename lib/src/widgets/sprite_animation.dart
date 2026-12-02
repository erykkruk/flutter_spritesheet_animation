import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../controller/sprite_animation_controller.dart';
import '../models/models.dart';

/// A widget that renders animated sprites from a spritesheet image.
///
/// Supports two modes:
///
/// - **Grid mode** ([SpriteAnimation.grid]): Frames laid out in a uniform grid.
/// - **Atlas mode** ([SpriteAnimation.atlas]): Frames defined by a JSON atlas
///   (TexturePacker or Aseprite format) with optional named animations.
///
/// ```dart
/// SpriteAnimation.grid(
///   image: AssetImage('assets/explosion.png'),
///   columns: 8,
///   rows: 4,
///   frameCount: 30,
///   fps: 24,
/// )
/// ```
class SpriteAnimation extends StatefulWidget {
  /// Creates a grid-based sprite animation.
  ///
  /// Frames are assumed to be arranged in a uniform grid of [columns] x [rows].
  /// [frameCount] defaults to `columns * rows` if not specified.
  const SpriteAnimation.grid({
    super.key,
    required this.image,
    required this.columns,
    required this.rows,
    this.frameCount,
    this.fps = 12,
    this.autoPlay = true,
    this.loop = true,
    this.mode = PlayMode.forward,
    this.blendMode = BlendMode.srcOver,
    this.filterQuality = FilterQuality.low,
    this.onFrame,
    this.onComplete,
    this.controller,
    this.fit = BoxFit.contain,
    this.width,
    this.height,
    this.flipX = false,
    this.flipY = false,
  }) : atlas = null,
       animation = null,
       useOriginalSize = false;

  /// Creates an atlas-based sprite animation.
  ///
  /// Frames are defined by a [SpriteAtlas]. If the atlas contains named
  /// animations (frameTags), use [animation] to select one.
  const SpriteAnimation.atlas({
    super.key,
    required this.image,
    required this.atlas,
    this.animation,
    this.fps = 12,
    this.autoPlay = true,
    this.loop = true,
    this.mode = PlayMode.forward,
    this.blendMode = BlendMode.srcOver,
    this.filterQuality = FilterQuality.low,
    this.onFrame,
    this.onComplete,
    this.controller,
    this.fit = BoxFit.contain,
    this.width,
    this.height,
    this.flipX = false,
    this.flipY = false,
    this.useOriginalSize = false,
  }) : columns = null,
       rows = null,
       frameCount = null;

  /// The spritesheet image provider.
  final ImageProvider image;

  /// Number of columns in the grid (grid mode only).
  final int? columns;

  /// Number of rows in the grid (grid mode only).
  final int? rows;

  /// Total number of frames. Defaults to `columns * rows` in grid mode.
  final int? frameCount;

  /// The parsed atlas data (atlas mode only).
  final SpriteAtlas? atlas;

  /// Named animation to play from the atlas (atlas mode only).
  final String? animation;

  /// Frames per second.
  final double fps;

  /// Whether to start playing automatically.
  final bool autoPlay;

  /// Whether to loop the animation.
  final bool loop;

  /// Playback direction mode.
  final PlayMode mode;

  /// Blend mode used when painting the sprite.
  final BlendMode blendMode;

  /// Sampling quality used when a frame is drawn at a different size than it
  /// has in the spritesheet.
  ///
  /// Defaults to [FilterQuality.low], which smooths the frame with bilinear
  /// filtering. Use [FilterQuality.none] (nearest-neighbor) for pixel art,
  /// which would otherwise look blurry. Devices with a pixel ratio above 1
  /// scale every frame, even when the widget matches the frame size.
  final FilterQuality filterQuality;

  /// Called when the frame changes.
  ///
  /// When null, a callback already set on an external [controller] is kept.
  final ValueChanged<int>? onFrame;

  /// Called when a non-looping animation completes.
  ///
  /// When null, a callback already set on an external [controller] is kept.
  final VoidCallback? onComplete;

  /// Optional external controller for programmatic playback control.
  final SpriteAnimationController? controller;

  /// How the sprite should be inscribed into the available space.
  final BoxFit fit;

  /// Fixed width. If null, sizes to parent constraints.
  final double? width;

  /// Fixed height. If null, sizes to parent constraints.
  final double? height;

  /// Mirrors the sprite horizontally, e.g. to face a character left with
  /// right-facing art.
  ///
  /// The sprite is mirrored in place: it keeps the position and size it has
  /// unflipped. Changing it repaints immediately, also while paused.
  final bool flipX;

  /// Mirrors the sprite vertically.
  ///
  /// The sprite is mirrored in place: it keeps the position and size it has
  /// unflipped. Changing it repaints immediately, also while paused.
  final bool flipY;

  /// Lays out trimmed atlas frames inside their original, untrimmed size
  /// (atlas mode only, always false in grid mode).
  ///
  /// Exporters such as TexturePacker (by default) and Aseprite (with "Trim")
  /// cut the transparent border off each frame and record the original size
  /// (`sourceSize`) and where the trimmed pixels sat in it
  /// (`spriteSourceSize`). By default each trimmed frame is fitted on its
  /// own, so an animation whose frames were trimmed differently jumps and
  /// changes scale from frame to frame.
  ///
  /// When true, [fit] is applied to the original size and every frame is
  /// drawn at its recorded offset within it, so the animation stays in place
  /// exactly as it was drawn. Frames without a `sourceSize` and rotated
  /// frames are drawn as before.
  ///
  /// Defaults to false, which keeps the behaviour of earlier versions.
  final bool useOriginalSize;

  /// Whether this is a grid-based animation.
  bool get isGrid => columns != null && rows != null;

  /// Pre-caches a spritesheet image so it's instantly available when the
  /// widget builds, eliminating the empty-frame loading flash.
  ///
  /// Call this during app startup or before navigating to a screen that
  /// uses sprite animations:
  ///
  /// ```dart
  /// await SpriteAnimation.precache(
  ///   const AssetImage('assets/explosion.png'),
  ///   context,
  /// );
  /// ```
  ///
  /// To precache multiple spritesheets in parallel:
  ///
  /// ```dart
  /// await SpriteAnimation.precacheAll([
  ///   const AssetImage('assets/idle.png'),
  ///   const AssetImage('assets/walk.png'),
  ///   const AssetImage('assets/attack.png'),
  /// ], context);
  /// ```
  static Future<void> precache(ImageProvider image, BuildContext context) {
    return precacheImage(image, context);
  }

  /// Pre-caches multiple spritesheet images in parallel.
  ///
  /// All images are loaded concurrently via [Future.wait].
  static Future<void> precacheAll(
    List<ImageProvider> images,
    BuildContext context,
  ) {
    return Future.wait(images.map((image) => precacheImage(image, context)));
  }

  @override
  State<SpriteAnimation> createState() => _SpriteAnimationState();
}

class _SpriteAnimationState extends State<SpriteAnimation>
    with SingleTickerProviderStateMixin {
  late SpriteAnimationController _controller;
  bool _ownsController = false;
  ui.Image? _loadedImage;
  ImageStream? _imageStream;
  ImageStreamListener? _imageStreamListener;

  // Pre-computed grid frame rects — avoids recalculation during paint.
  List<Rect>? _gridRects;

  // Reusable Paint object — avoids allocation per frame.
  final Paint _spritePaint = Paint()..isAntiAlias = false;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveImage();
  }

  @override
  void didUpdateWidget(covariant SpriteAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Handle controller change
    if (widget.controller != oldWidget.controller) {
      _disposeController();
      _initController();
    } else {
      // Callbacks are usually closures recreated on every build; without
      // this the controller keeps calling the ones from the first build.
      if (widget.onFrame != oldWidget.onFrame) {
        _controller.onFrame = widget.onFrame;
      }
      if (widget.onComplete != oldWidget.onComplete) {
        _controller.onComplete = widget.onComplete;
      }
    }

    // Handle image change
    if (widget.image != oldWidget.image) {
      _gridRects = null;
      _resolveImage();
    }

    // Sync widget config to controller only when we own it.
    // External controllers manage their own fps/mode/loop.
    if (_ownsController) {
      _controller.fps = widget.fps;
      _controller.mode = widget.mode;
      _controller.loop = widget.loop;
    }

    // Handle animation name change (atlas mode)
    if (widget.atlas != null && widget.animation != oldWidget.animation) {
      final name = widget.animation ?? widget.atlas!.animationNames.first;
      _controller.setAnimation(name, atlas: widget.atlas!);
    }

    // Rebuild grid rects and the frame count if grid config changed.
    // _onImageLoaded only runs for a new image, so nothing else would.
    if (widget.columns != oldWidget.columns ||
        widget.rows != oldWidget.rows ||
        widget.frameCount != oldWidget.frameCount) {
      _gridRects = null;
      if (widget.isGrid) {
        _controller.setupGrid(
          totalFrames: widget.frameCount ?? (widget.columns! * widget.rows!),
          autoStart: false,
        );
        _buildGridRects();
      }
    }
  }

  void _initController() {
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
    } else {
      _controller = SpriteAnimationController(
        fps: widget.fps,
        mode: widget.mode,
        loop: widget.loop,
        autoPlay: widget.autoPlay,
      );
      _ownsController = true;
    }

    _controller.attach(this);
    // An external controller may carry its own callbacks (see the README's
    // repeatCount example), so only replace them with ones the widget has.
    if (_ownsController || widget.onFrame != null) {
      _controller.onFrame = widget.onFrame;
    }
    if (_ownsController || widget.onComplete != null) {
      _controller.onComplete = widget.onComplete;
    }

    _setupFrames();
  }

  void _setupFrames() {
    if (widget.isGrid) {
      final total = widget.frameCount ?? (widget.columns! * widget.rows!);
      _controller.setupGrid(totalFrames: total);
    } else if (widget.atlas != null) {
      _controller.setupAtlas(
        atlas: widget.atlas!,
        animationName: widget.animation,
      );
    }
  }

  void _disposeController() {
    if (_ownsController) {
      _controller.dispose();
    } else {
      // External controller: stop the ticker created by this widget's
      // TickerProvider. SingleTickerProviderStateMixin.dispose() asserts the
      // ticker is inactive. The controller itself is NOT disposed — the
      // caller manages its lifecycle.
      if (_controller.isPlaying) {
        _controller.pause();
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Grid rect pre-computation
  // ---------------------------------------------------------------------------

  /// Pre-computes all grid source rects once when the image loads.
  /// This moves division and multiplication out of the paint loop.
  void _buildGridRects() {
    final image = _loadedImage;
    final columns = widget.columns;
    final rows = widget.rows;
    if (image == null || columns == null || rows == null) return;

    final frameWidth = image.width / columns;
    final frameHeight = image.height / rows;
    final total = widget.frameCount ?? (columns * rows);

    _gridRects = List<Rect>.generate(total, (i) {
      final col = i % columns;
      final row = i ~/ columns;
      return Rect.fromLTWH(
        col * frameWidth,
        row * frameHeight,
        frameWidth,
        frameHeight,
      );
    }, growable: false);
  }

  // ---------------------------------------------------------------------------
  // Image loading
  // ---------------------------------------------------------------------------

  void _resolveImage() {
    _disposeImageStream();

    final imageConfig = createLocalImageConfiguration(context);
    _imageStream = widget.image.resolve(imageConfig);
    _imageStreamListener = ImageStreamListener(
      _onImageLoaded,
      onError: _onImageError,
    );
    _imageStream!.addListener(_imageStreamListener!);
  }

  void _onImageLoaded(ImageInfo info, bool synchronousCall) {
    if (mounted) {
      setState(() {
        _loadedImage = info.image;
        _gridRects = null;
        if (widget.isGrid) {
          _buildGridRects();
        }
      });
    }
  }

  void _onImageError(Object error, StackTrace? stackTrace) {
    debugPrint('SpriteAnimation: Failed to load image: $error');
  }

  void _disposeImageStream() {
    if (_imageStreamListener != null && _imageStream != null) {
      _imageStream!.removeListener(_imageStreamListener!);
    }
    _imageStream = null;
    _imageStreamListener = null;
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (_loadedImage == null) {
      return SizedBox(width: widget.width, height: widget.height);
    }

    _spritePaint
      ..blendMode = widget.blendMode
      ..filterQuality = widget.filterQuality;

    return CustomPaint(
      size: Size(
        widget.width ?? double.infinity,
        widget.height ?? double.infinity,
      ),
      painter: _SpritePainter(
        image: _loadedImage!,
        controller: _controller,
        gridRects: _gridRects,
        spritePaint: _spritePaint,
        blendMode: widget.blendMode,
        filterQuality: widget.filterQuality,
        fit: widget.fit,
        flipX: widget.flipX,
        flipY: widget.flipY,
        useOriginalSize: widget.useOriginalSize,
      ),
    );
  }

  @override
  void dispose() {
    _disposeImageStream();
    _disposeController();
    super.dispose();
  }
}

// ---------------------------------------------------------------------------
// Custom Painter
// ---------------------------------------------------------------------------

class _SpritePainter extends CustomPainter {
  _SpritePainter({
    required this.image,
    required this.controller,
    this.gridRects,
    required this.spritePaint,
    required this.blendMode,
    required this.filterQuality,
    required this.fit,
    required this.flipX,
    required this.flipY,
    required this.useOriginalSize,
  }) : super(repaint: controller);

  final ui.Image image;
  final SpriteAnimationController controller;
  final List<Rect>? gridRects;
  final Paint spritePaint;
  final BlendMode blendMode;
  final FilterQuality filterQuality;
  final BoxFit fit;
  final bool flipX;
  final bool flipY;
  final bool useOriginalSize;

  @override
  void paint(Canvas canvas, Size size) {
    // Read frame data directly from controller — no intermediate copies.
    final frame = controller.currentFrame;
    final frameData = controller.currentFrameData;

    final Rect srcRect;

    if (frameData != null) {
      srcRect = frameData.rect;
    } else if (gridRects != null && frame < gridRects!.length) {
      srcRect = gridRects![frame];
    } else {
      return;
    }

    final sourceSize = useOriginalSize && frameData != null
        ? frameData.sourceSize
        : null;
    final layoutsInOriginalSize =
        sourceSize != null &&
        !frameData!.rotated &&
        sourceSize.width > 0 &&
        sourceSize.height > 0;

    final layoutSize = layoutsInOriginalSize
        ? sourceSize
        : Size(srcRect.width, srcRect.height);
    final fittedSizes = applyBoxFit(fit, layoutSize, size);
    final layoutRect = Alignment.center.inscribe(
      fittedSizes.destination,
      Offset.zero & size,
    );

    final Rect destinationRect;
    if (layoutsInOriginalSize) {
      final scaleX = layoutRect.width / sourceSize.width;
      final scaleY = layoutRect.height / sourceSize.height;
      destinationRect = Rect.fromLTWH(
        layoutRect.left + frameData.offset.dx * scaleX,
        layoutRect.top + frameData.offset.dy * scaleY,
        srcRect.width * scaleX,
        srcRect.height * scaleY,
      );
    } else {
      destinationRect = layoutRect;
    }

    if (!flipX && !flipY) {
      canvas.drawImageRect(image, srcRect, destinationRect, spritePaint);
      return;
    }

    // Mirror around the layout box, not the drawn rect, so a trimmed frame
    // lands where its untrimmed counterpart would after flipping.
    final center = layoutRect.center;
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(flipX ? -1 : 1, flipY ? -1 : 1)
      ..translate(-center.dx, -center.dy)
      ..drawImageRect(image, srcRect, destinationRect, spritePaint)
      ..restore();
  }

  /// Only called when build() runs (image/config change) — NOT per frame.
  /// Per-frame repaints are driven by the `repaint` listenable on CustomPaint.
  @override
  bool shouldRepaint(covariant _SpritePainter oldDelegate) =>
      image != oldDelegate.image ||
      gridRects != oldDelegate.gridRects ||
      fit != oldDelegate.fit ||
      flipX != oldDelegate.flipX ||
      flipY != oldDelegate.flipY ||
      useOriginalSize != oldDelegate.useOriginalSize ||
      // spritePaint is the same reused object in both delegates, so its
      // settings have to be compared through these copies.
      blendMode != oldDelegate.blendMode ||
      filterQuality != oldDelegate.filterQuality;
}
