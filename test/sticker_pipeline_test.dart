import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sticker_collector/core/image/auto_cutout_sticker_processor.dart';
import 'package:sticker_collector/core/image/brush_mask_processor.dart';
import 'package:sticker_collector/core/image/mask_post_processor.dart';
import 'package:sticker_collector/core/image/ml_segmenter.dart';
import 'package:sticker_collector/core/image/mlkit_selfie_foreground_segmenter.dart';
import 'package:sticker_collector/core/image/polygon_mask_processor.dart';
import 'package:sticker_collector/core/image/sticker_border_renderer.dart';
import 'package:sticker_collector/core/image/sticker_processor.dart';
import 'package:sticker_collector/core/image/thumbnail_generator.dart';
import 'package:sticker_collector/core/storage/local_file_storage.dart';
import 'package:sticker_collector/features/stickers/data/local_sticker_repository.dart';
import 'package:sticker_collector/features/stickers/data/sticker_entry.dart';

void main() {
  late Directory tempDir;
  late LocalFileStorage storage;
  late ThumbnailGenerator thumbnails;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('sticker_test_');
    PathProviderPlatform.instance = _FakePathProvider(tempDir.path);
    storage = LocalFileStorage();
    thumbnails = ThumbnailGenerator(storage);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('polygon mask creates a transparent PNG outside the polygon', () async {
    final sourcePath = '${tempDir.path}/source.png';
    await _writeSolidImage(sourcePath, width: 20, height: 20);

    final processor = PolygonMaskProcessor(storage, thumbnails);
    final result = await processor.process(
      id: 'polygon',
      originalImagePath: sourcePath,
      polygonPoints: const [
        StickerPoint(xNormalized: 0.25, yNormalized: 0.25),
        StickerPoint(xNormalized: 0.75, yNormalized: 0.25),
        StickerPoint(xNormalized: 0.75, yNormalized: 0.75),
        StickerPoint(xNormalized: 0.25, yNormalized: 0.75),
      ],
      style: const StickerStyle(
        borderEnabled: false,
        trimTransparentPadding: false,
      ),
    );

    final output = img.decodePng(
      await File(result.stickerImagePath).readAsBytes(),
    )!;
    final mask = img.decodePng(
      await File(result.maskImagePath!).readAsBytes(),
    )!;

    expect(output.getPixel(10, 10).a, 255);
    expect(output.getPixel(0, 0).a, 0);
    expect(mask.getPixel(10, 10).r, 255);
    expect(mask.getPixel(0, 0).r, 0);
  });

  test(
    'border renderer follows alpha silhouette rather than image rectangle',
    () {
      final cutout = img.Image(width: 5, height: 5, numChannels: 4);
      img.fill(cutout, color: img.ColorRgba8(0, 0, 0, 0));
      cutout.setPixelRgba(2, 2, 200, 20, 20, 255);

      final rendered = const StickerBorderRenderer().render(
        cutout,
        const StickerStyle(
          borderEnabled: true,
          borderWidth: 1,
          borderColorArgb: 0xFFFFFFFF,
        ),
      );

      expect(rendered.getPixel(4, 3).a, 255);
      expect(rendered.getPixel(3, 4).a, 255);
      expect(rendered.getPixel(0, 0).a, 0);
      expect(rendered.getPixel(rendered.width - 1, rendered.height - 1).a, 0);
    },
  );

  test('brush erase and restore update the saved mask bitmap', () async {
    final sourcePath = '${tempDir.path}/brush-source.png';
    await _writeSolidImage(sourcePath, width: 24, height: 24);

    final processor = BrushMaskProcessor(storage, thumbnails);
    final erased = await processor.process(
      id: 'brush',
      originalImagePath: sourcePath,
      maskImagePath: null,
      strokes: const [
        BrushStroke(
          points: [StickerPoint(xNormalized: 0.5, yNormalized: 0.5)],
          radiusNormalized: 0.1,
          restore: false,
        ),
      ],
      style: const StickerStyle(
        borderEnabled: false,
        trimTransparentPadding: false,
      ),
    );
    final erasedMask = img.decodePng(
      await File(erased.maskImagePath!).readAsBytes(),
    )!;
    expect(erasedMask.getPixel(12, 12).r, 0);
    expect(erasedMask.getPixel(0, 0).r, 255);

    final restored = await processor.process(
      id: 'brush',
      originalImagePath: sourcePath,
      maskImagePath: erased.maskImagePath,
      strokes: const [
        BrushStroke(
          points: [StickerPoint(xNormalized: 0.5, yNormalized: 0.5)],
          radiusNormalized: 0.1,
          restore: true,
        ),
      ],
      style: const StickerStyle(
        borderEnabled: false,
        trimTransparentPadding: false,
      ),
    );
    final restoredMask = img.decodePng(
      await File(restored.maskImagePath!).readAsBytes(),
    )!;
    expect(restoredMask.getPixel(12, 12).r, 255);
  });

  test('thumbnail generation preserves PNG alpha transparency', () async {
    final source = img.Image(width: 40, height: 40, numChannels: 4);
    img.fill(source, color: img.ColorRgba8(0, 0, 0, 0));
    for (var y = 10; y < 30; y++) {
      for (var x = 10; x < 30; x++) {
        source.setPixelRgba(x, y, 30, 90, 180, 255);
      }
    }
    final sourcePath = '${tempDir.path}/transparent.png';
    await File(sourcePath).writeAsBytes(img.encodePng(source));

    final thumbPath = await thumbnails.generate(
      id: 'thumb',
      sourceImagePath: sourcePath,
    );
    final thumb = img.decodePng(await File(thumbPath).readAsBytes())!;

    expect(thumbPath.endsWith('.png'), isTrue);
    expect(thumb.getPixel(0, 0).a, 0);
    expect(thumb.getPixel(thumb.width ~/ 2, thumb.height ~/ 2).a, 255);
  });

  test('ML mask post-processing keeps the central object-like region', () {
    final alpha = List<int>.filled(48 * 48, 0);
    _paintCircle(alpha, 48, 48, centerX: 24, centerY: 24, radius: 9);
    _paintCircle(alpha, 48, 48, centerX: 5, centerY: 5, radius: 3);

    final result = const MaskPostProcessor().process(
      alphaMask: alpha,
      width: 48,
      height: 48,
      segmenterConfidence: 0.9,
    );

    expect(result.isUsable, isTrue);
    expect(result.mask.getPixel(24, 24).r, greaterThan(180));
    expect(result.mask.getPixel(5, 5).r, lessThan(80));
  });

  test('small noisy mask components are removed', () {
    final alpha = List<int>.filled(40 * 40, 0);
    _paintCircle(alpha, 40, 40, centerX: 20, centerY: 20, radius: 8);
    alpha[1 * 40 + 1] = 255;
    alpha[37 * 40 + 37] = 255;

    final result = const MaskPostProcessor().process(
      alphaMask: alpha,
      width: 40,
      height: 40,
      segmenterConfidence: 0.9,
    );

    expect(result.mask.getPixel(20, 20).r, greaterThan(180));
    expect(result.mask.getPixel(1, 1).r, lessThan(80));
    expect(result.mask.getPixel(37, 37).r, lessThan(80));
  });

  test('mask post-processing fills holes inside foreground', () {
    final alpha = List<int>.filled(44 * 44, 0);
    _paintCircle(alpha, 44, 44, centerX: 22, centerY: 22, radius: 12);
    _paintCircle(alpha, 44, 44, centerX: 22, centerY: 22, radius: 4, value: 0);

    final result = const MaskPostProcessor().process(
      alphaMask: alpha,
      width: 44,
      height: 44,
      segmenterConfidence: 0.9,
    );

    expect(result.isUsable, isTrue);
    expect(result.mask.getPixel(22, 22).r, greaterThan(180));
  });

  test('ML Kit confidence values convert to alpha mask bytes', () {
    final alpha = MlKitSelfieForegroundSegmenter.confidenceMaskToAlpha([
      -0.2,
      0.0,
      0.5,
      1.0,
      1.8,
    ]);

    expect(alpha, [0, 0, 128, 255, 255]);
  });

  test(
    'auto cutout output has transparent background outside object',
    () async {
      final sourcePath = '${tempDir.path}/ml-source.png';
      await _writeSolidImage(sourcePath, width: 64, height: 64);
      final processor = AutoCutoutStickerProcessor(
        storage,
        thumbnails,
        segmenter: _FakeSegmenter.circle(width: 64, height: 64),
      );

      final result = await processor.process(
        inputImagePath: sourcePath,
        style: const StickerStyle(
          borderEnabled: false,
          trimTransparentPadding: false,
        ),
      );
      final output = img.decodePng(
        await File(result.stickerImagePath).readAsBytes(),
      )!;

      expect(result.usedAutoCutout, isTrue);
      expect(output.getPixel(32, 32).a, greaterThan(180));
      expect(output.getPixel(0, 0).a, lessThan(40));
      expect(result.maskImagePath, isNotNull);
    },
  );

  test('invalid ML mask falls back safely', () async {
    final sourcePath = '${tempDir.path}/bad-ml-source.png';
    await _writeSolidImage(sourcePath, width: 36, height: 36);
    final processor = AutoCutoutStickerProcessor(
      storage,
      thumbnails,
      segmenter: _FakeSegmenter.empty(width: 36, height: 36),
    );

    final result = await processor.process(inputImagePath: sourcePath);

    expect(result.usedAutoCutout, isFalse);
    expect(result.maskImagePath, isNull);
    expect(result.processingNote, contains('fallback'));
    expect(File(result.stickerImagePath).existsSync(), isTrue);
  });

  test(
    'repository JSON survives reload and delete removes associated files',
    () async {
      final paths = <String, String>{};
      for (final name in ['original', 'cropped', 'final', 'thumb', 'mask']) {
        final file = File('${tempDir.path}/$name.bin');
        await file.writeAsString(name);
        paths[name] = file.path;
      }

      final repository = LocalStickerRepository(storage);
      final entry = StickerEntry(
        id: 'saved',
        originalImagePath: paths['original']!,
        croppedImagePath: paths['cropped'],
        stickerImagePath: paths['final']!,
        thumbnailPath: paths['thumb']!,
        maskImagePath: paths['mask'],
        polygonPoints: const [StickerPoint(xNormalized: 0.1, yNormalized: 0.2)],
        usedAutoCutout: true,
        processingNote: 'ok',
        title: 'Saved sticker',
        createdAt: DateTime.utc(2026, 6, 16, 1, 2, 3),
        updatedAt: DateTime.utc(2026, 6, 16, 1, 3, 3),
      );

      await repository.save(entry);

      final reloaded = await LocalStickerRepository(storage).getById('saved');
      expect(reloaded, isNotNull);
      expect(reloaded!.title, 'Saved sticker');
      expect(reloaded.maskImagePath, paths['mask']);
      expect(reloaded.polygonPoints!.single.xNormalized, 0.1);

      await repository.delete('saved');

      for (final path in paths.values) {
        expect(File(path).existsSync(), isFalse);
      }
      expect(await repository.getById('saved'), isNull);
    },
  );

  test('large images are resized before polygon processing', () async {
    final sourcePath = '${tempDir.path}/large.png';
    await _writeSolidImage(sourcePath, width: 2600, height: 1200);

    final processor = PolygonMaskProcessor(storage, thumbnails);
    final result = await processor.process(
      id: 'large',
      originalImagePath: sourcePath,
      polygonPoints: const [
        StickerPoint(xNormalized: 0.1, yNormalized: 0.1),
        StickerPoint(xNormalized: 0.9, yNormalized: 0.1),
        StickerPoint(xNormalized: 0.9, yNormalized: 0.9),
        StickerPoint(xNormalized: 0.1, yNormalized: 0.9),
      ],
      style: const StickerStyle(borderEnabled: false),
    );

    expect(result.originalWidth, 2048);
    expect(result.originalHeight, lessThan(1200));
    expect(File(result.stickerImagePath).existsSync(), isTrue);
  });
}

void _paintCircle(
  List<int> alpha,
  int width,
  int height, {
  required int centerX,
  required int centerY,
  required int radius,
  int value = 255,
}) {
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final dx = x - centerX;
      final dy = y - centerY;
      if (dx * dx + dy * dy <= radius * radius) {
        alpha[y * width + x] = value;
      }
    }
  }
}

Future<void> _writeSolidImage(
  String path, {
  required int width,
  required int height,
}) async {
  final image = img.Image(width: width, height: height, numChannels: 4);
  img.fill(image, color: img.ColorRgba8(220, 40, 40, 255));
  await File(path).writeAsBytes(img.encodePng(image));
}

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.path);

  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

class _FakeSegmenter implements ForegroundSegmenter {
  const _FakeSegmenter(this.width, this.height, this.mask, this.confidence);

  factory _FakeSegmenter.circle({required int width, required int height}) {
    final mask = List<int>.filled(width * height, 0);
    _paintCircle(
      mask,
      width,
      height,
      centerX: width ~/ 2,
      centerY: height ~/ 2,
      radius: width ~/ 4,
    );
    return _FakeSegmenter(width, height, mask, 0.92);
  }

  factory _FakeSegmenter.empty({required int width, required int height}) {
    return _FakeSegmenter(
      width,
      height,
      List<int>.filled(width * height, 0),
      0,
    );
  }

  final int width;
  final int height;
  final List<int> mask;
  final double confidence;

  @override
  Future<SegmentationResult> segment(String imagePath) async {
    return SegmentationResult(
      width: width,
      height: height,
      alphaMask: mask,
      confidence: confidence,
      note: 'Fake test segmenter',
    );
  }
}
