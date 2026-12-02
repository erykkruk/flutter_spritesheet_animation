import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_spritesheet_animation/flutter_spritesheet_animation.dart';
import 'package:flutter_test/flutter_test.dart';

const int _kSheetSize = 2;
const int _kTrimSourceSize = 4;
const double _kRenderSize = 40;
const double _kCellSize = _kRenderSize / _kTrimSourceSize;
const int _kBytesPerPixel = 4;
const int _kTransparent = 0;

const Color _kTopLeft = Color(0xFFFF0000);
const Color _kTopRight = Color(0xFF0000FF);
const Color _kBottomLeft = Color(0xFF00FF00);
const Color _kBottomRight = Color(0xFFFFFFFF);

const String _kAnimationName = 'only';

class _ReadyImage extends ImageProvider<_ReadyImage> {
  const _ReadyImage(this.image);

  final ui.Image image;

  @override
  Future<_ReadyImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_ReadyImage>(this);

  @override
  ImageStreamCompleter loadImage(
    _ReadyImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(
    SynchronousFuture<ImageInfo>(ImageInfo(image: image.clone())),
  );
}

/// A 2x2 sheet with one distinct color per pixel, so every mirroring maps
/// to a different color in each corner.
Future<ui.Image> _createQuadrantSheet() {
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
    ..drawRect(const Rect.fromLTWH(0, 0, 1, 1), Paint()..color = _kTopLeft)
    ..drawRect(const Rect.fromLTWH(1, 0, 1, 1), Paint()..color = _kTopRight)
    ..drawRect(const Rect.fromLTWH(0, 1, 1, 1), Paint()..color = _kBottomLeft)
    ..drawRect(const Rect.fromLTWH(1, 1, 1, 1), Paint()..color = _kBottomRight);
  return recorder.endRecording().toImage(_kSheetSize, _kSheetSize);
}

/// RGBA value as read from `toByteData()` for an opaque [color].
int _rgba(Color color) => (color.toARGB32() << 8 | 0xFF) & 0xFFFFFFFF;

/// One trimmed frame: the red top-left pixel of the sheet, which sat at
/// [offsetX], [offsetY] inside a 4x4 original frame.
SpriteAtlas _trimmedAtlas({required int offsetX, required int offsetY}) {
  return SpriteAtlas.fromJson(
    jsonEncode({
      'frames': [
        {
          'frame': {'x': 0, 'y': 0, 'w': 1, 'h': 1},
          'rotated': false,
          'trimmed': true,
          'spriteSourceSize': {'x': offsetX, 'y': offsetY, 'w': 1, 'h': 1},
          'sourceSize': {'w': _kTrimSourceSize, 'h': _kTrimSourceSize},
        },
      ],
    }),
  );
}

void main() {
  const boundaryKey = Key('boundary');
  late _ReadyImage image;
  late SpriteAtlas fullAtlas;

  setUpAll(() async {
    image = _ReadyImage(await _createQuadrantSheet());
    final frames = [
      SpriteFrame(
        rect: Rect.fromLTWH(
          0,
          0,
          _kSheetSize.toDouble(),
          _kSheetSize.toDouble(),
        ),
      ),
    ];
    fullAtlas = SpriteAtlas(
      frames: frames,
      animations: {
        _kAnimationName: SpriteAnimationData(
          name: _kAnimationName,
          frames: frames,
        ),
      },
    );
  });

  Widget harness(Widget child) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(key: boundaryKey, child: child),
      ),
    );
  }

  Widget grid({bool flipX = false, bool flipY = false}) {
    return harness(
      SpriteAnimation.grid(
        image: image,
        columns: 1,
        rows: 1,
        autoPlay: false,
        filterQuality: FilterQuality.none,
        fit: BoxFit.fill,
        width: _kRenderSize,
        height: _kRenderSize,
        flipX: flipX,
        flipY: flipY,
      ),
    );
  }

  Widget trimmed(
    SpriteAtlas atlas, {
    bool useOriginalSize = true,
    bool flipX = false,
  }) {
    return harness(
      SpriteAnimation.atlas(
        image: image,
        atlas: atlas,
        autoPlay: false,
        filterQuality: FilterQuality.none,
        fit: BoxFit.fill,
        width: _kRenderSize,
        height: _kRenderSize,
        useOriginalSize: useOriginalSize,
        flipX: flipX,
      ),
    );
  }

  Future<ByteData> render(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(boundaryKey),
    );
    final bytes = await tester.runAsync(() async {
      final rendered = await boundary.toImage();
      final data = await rendered.toByteData();
      rendered.dispose();
      return data!;
    });
    return bytes!;
  }

  int pixelAt(ByteData bytes, double x, double y) {
    final index = (y.toInt() * _kRenderSize.toInt() + x.toInt());
    return bytes.getUint32(index * _kBytesPerPixel);
  }

  /// Colors at the centers of the four quadrants: TL, TR, BL, BR.
  Future<List<int>> corners(WidgetTester tester) async {
    final bytes = await render(tester);
    const near = _kRenderSize / 4;
    const far = _kRenderSize * 3 / 4;
    return [
      pixelAt(bytes, near, near),
      pixelAt(bytes, far, near),
      pixelAt(bytes, near, far),
      pixelAt(bytes, far, far),
    ];
  }

  /// Color at the center of cell ([column], [row]) of the 4x4 trim layout.
  int cellAt(ByteData bytes, int column, int row) =>
      pixelAt(bytes, (column + 0.5) * _kCellSize, (row + 0.5) * _kCellSize);

  group('flipX / flipY', () {
    testWidgets('default to false on both constructors', (tester) async {
      final gridWidget = SpriteAnimation.grid(
        image: image,
        columns: 1,
        rows: 1,
      );
      final atlasWidget = SpriteAnimation.atlas(image: image, atlas: fullAtlas);

      expect(gridWidget.flipX, isFalse);
      expect(gridWidget.flipY, isFalse);
      expect(atlasWidget.flipX, isFalse);
      expect(atlasWidget.flipY, isFalse);
    });

    testWidgets('draw unmirrored by default', (tester) async {
      await tester.pumpWidget(grid());
      await tester.pump();

      expect(await corners(tester), [
        _rgba(_kTopLeft),
        _rgba(_kTopRight),
        _rgba(_kBottomLeft),
        _rgba(_kBottomRight),
      ]);
    });

    testWidgets('flipX mirrors left and right', (tester) async {
      await tester.pumpWidget(grid(flipX: true));
      await tester.pump();

      expect(await corners(tester), [
        _rgba(_kTopRight),
        _rgba(_kTopLeft),
        _rgba(_kBottomRight),
        _rgba(_kBottomLeft),
      ]);
    });

    testWidgets('flipY mirrors top and bottom', (tester) async {
      await tester.pumpWidget(grid(flipY: true));
      await tester.pump();

      expect(await corners(tester), [
        _rgba(_kBottomLeft),
        _rgba(_kBottomRight),
        _rgba(_kTopLeft),
        _rgba(_kTopRight),
      ]);
    });

    testWidgets('flipX and flipY together rotate by 180 degrees', (
      tester,
    ) async {
      await tester.pumpWidget(grid(flipX: true, flipY: true));
      await tester.pump();

      expect(await corners(tester), [
        _rgba(_kBottomRight),
        _rgba(_kBottomLeft),
        _rgba(_kTopRight),
        _rgba(_kTopLeft),
      ]);
    });

    testWidgets('flipX works in atlas mode', (tester) async {
      await tester.pumpWidget(
        harness(
          SpriteAnimation.atlas(
            image: image,
            atlas: fullAtlas,
            autoPlay: false,
            filterQuality: FilterQuality.none,
            fit: BoxFit.fill,
            width: _kRenderSize,
            height: _kRenderSize,
            flipX: true,
          ),
        ),
      );
      await tester.pump();

      expect((await corners(tester)).first, _rgba(_kTopRight));
    });

    testWidgets('mirrors in place with a letterboxing fit', (tester) async {
      // A 2x1 frame contained in a square box leaves empty bands above and
      // below; flipping must not move the sprite into them.
      final wide = [const SpriteFrame(rect: Rect.fromLTWH(0, 0, 2, 1))];
      final atlas = SpriteAtlas(
        frames: wide,
        animations: {
          _kAnimationName: SpriteAnimationData(
            name: _kAnimationName,
            frames: wide,
          ),
        },
      );
      await tester.pumpWidget(
        harness(
          SpriteAnimation.atlas(
            image: image,
            atlas: atlas,
            autoPlay: false,
            filterQuality: FilterQuality.none,
            width: _kRenderSize,
            height: _kRenderSize,
            flipX: true,
            flipY: true,
          ),
        ),
      );
      await tester.pump();

      final bytes = await render(tester);
      const middle = _kRenderSize / 2;
      expect(pixelAt(bytes, middle / 2, middle), _rgba(_kTopRight));
      expect(pixelAt(bytes, middle * 3 / 2, middle), _rgba(_kTopLeft));
      expect(pixelAt(bytes, middle, 1), _kTransparent);
      expect(pixelAt(bytes, middle, _kRenderSize - 1), _kTransparent);
    });

    testWidgets('changing flipX repaints a paused animation', (tester) async {
      await tester.pumpWidget(grid());
      await tester.pump();
      expect((await corners(tester)).first, _rgba(_kTopLeft));

      await tester.pumpWidget(grid(flipX: true));

      expect((await corners(tester)).first, _rgba(_kTopRight));
    });

    testWidgets('changing flipY repaints a paused animation', (tester) async {
      await tester.pumpWidget(grid());
      await tester.pump();
      expect((await corners(tester)).first, _rgba(_kTopLeft));

      await tester.pumpWidget(grid(flipY: true));

      expect((await corners(tester)).first, _rgba(_kBottomLeft));
    });
  });

  group('useOriginalSize', () {
    testWidgets('defaults to false', (tester) async {
      final atlasWidget = SpriteAnimation.atlas(image: image, atlas: fullAtlas);
      final gridWidget = SpriteAnimation.grid(
        image: image,
        columns: 1,
        rows: 1,
      );

      expect(atlasWidget.useOriginalSize, isFalse);
      expect(gridWidget.useOriginalSize, isFalse);
    });

    testWidgets('off: a trimmed frame fills the box as before', (tester) async {
      await tester.pumpWidget(
        trimmed(_trimmedAtlas(offsetX: 2, offsetY: 1), useOriginalSize: false),
      );
      await tester.pump();

      expect(await corners(tester), everyElement(_rgba(_kTopLeft)));
    });

    testWidgets('on: draws the trimmed frame at its original offset', (
      tester,
    ) async {
      await tester.pumpWidget(trimmed(_trimmedAtlas(offsetX: 2, offsetY: 1)));
      await tester.pump();

      final bytes = await render(tester);
      expect(cellAt(bytes, 2, 1), _rgba(_kTopLeft));
      expect(cellAt(bytes, 0, 0), _kTransparent);
      expect(cellAt(bytes, 1, 1), _kTransparent);
      expect(cellAt(bytes, 3, 1), _kTransparent);
      expect(cellAt(bytes, 2, 2), _kTransparent);
    });

    testWidgets('on: flipX mirrors within the original size', (tester) async {
      await tester.pumpWidget(
        trimmed(_trimmedAtlas(offsetX: 2, offsetY: 1), flipX: true),
      );
      await tester.pump();

      final bytes = await render(tester);
      // Column 2 of 4 mirrors to column 4 - 2 - 1 = 1.
      expect(cellAt(bytes, 1, 1), _rgba(_kTopLeft));
      expect(cellAt(bytes, 2, 1), _kTransparent);
    });

    testWidgets('on: keeps frames without sourceSize as before', (
      tester,
    ) async {
      await tester.pumpWidget(trimmed(fullAtlas, useOriginalSize: true));
      await tester.pump();

      expect(await corners(tester), [
        _rgba(_kTopLeft),
        _rgba(_kTopRight),
        _rgba(_kBottomLeft),
        _rgba(_kBottomRight),
      ]);
    });

    testWidgets('on: an untrimmed frame with sourceSize is unchanged', (
      tester,
    ) async {
      final atlas = SpriteAtlas.fromJson(
        jsonEncode({
          'frames': [
            {
              'frame': {'x': 0, 'y': 0, 'w': 2, 'h': 2},
              'trimmed': false,
              'spriteSourceSize': {'x': 0, 'y': 0, 'w': 2, 'h': 2},
              'sourceSize': {'w': 2, 'h': 2},
            },
          ],
        }),
      );
      await tester.pumpWidget(trimmed(atlas));
      await tester.pump();

      expect(await corners(tester), [
        _rgba(_kTopLeft),
        _rgba(_kTopRight),
        _rgba(_kBottomLeft),
        _rgba(_kBottomRight),
      ]);
    });

    testWidgets('on: rotated frames are drawn as before', (tester) async {
      final atlas = SpriteAtlas.fromJson(
        jsonEncode({
          'frames': [
            {
              'frame': {'x': 0, 'y': 0, 'w': 1, 'h': 1},
              'rotated': true,
              'trimmed': true,
              'spriteSourceSize': {'x': 2, 'y': 1, 'w': 1, 'h': 1},
              'sourceSize': {'w': _kTrimSourceSize, 'h': _kTrimSourceSize},
            },
          ],
        }),
      );
      await tester.pumpWidget(trimmed(atlas));
      await tester.pump();

      expect(await corners(tester), everyElement(_rgba(_kTopLeft)));
    });

    testWidgets('changing useOriginalSize repaints a paused animation', (
      tester,
    ) async {
      final atlas = _trimmedAtlas(offsetX: 2, offsetY: 1);
      await tester.pumpWidget(trimmed(atlas, useOriginalSize: false));
      await tester.pump();
      expect(cellAt(await render(tester), 0, 0), _rgba(_kTopLeft));

      await tester.pumpWidget(trimmed(atlas));

      expect(cellAt(await render(tester), 0, 0), _kTransparent);
    });
  });
}
