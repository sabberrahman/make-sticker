import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

import '../storage/local_file_storage.dart';
import 'sticker_border_renderer.dart';
import 'sticker_processor.dart';
import 'thumbnail_generator.dart';
import 'transparent_png_utils.dart';

class BrushStroke {
  const BrushStroke({
    required this.points,
    required this.radiusNormalized,
    required this.restore,
  });

  final List<StickerPoint> points;
  final double radiusNormalized;
  final bool restore;
}

class BrushMaskProcessor {
  const BrushMaskProcessor(
    this._storage,
    this._thumbnailGenerator, {
    this._borderRenderer = const StickerBorderRenderer(),
  });

  final LocalFileStorage _storage;
  final ThumbnailGenerator _thumbnailGenerator;
  final StickerBorderRenderer _borderRenderer;

  Future<StickerProcessResult> process({
    required String id,
    required String originalImagePath,
    required String? maskImagePath,
    required List<BrushStroke> strokes,
    StickerStyle style = const StickerStyle(),
  }) async {
    final source = TransparentPngUtils.resizeToMax(
      await TransparentPngUtils.readImage(originalImagePath),
      2048,
    );
    final mask = maskImagePath != null && await File(maskImagePath).exists()
        ? img.copyResize(
            await TransparentPngUtils.readImage(maskImagePath),
            width: source.width,
            height: source.height,
          )
        : TransparentPngUtils.solidMask(source.width, source.height, 255);

    for (final stroke in strokes) {
      _applyStroke(mask, stroke);
    }

    final updatedMaskPath = await _storage.maskPath(id);
    await TransparentPngUtils.writePng(updatedMaskPath, mask);

    var cutout = TransparentPngUtils.applyMask(source, mask);
    cutout = _borderRenderer.render(cutout, style);
    if (style.trimTransparentPadding) {
      cutout = TransparentPngUtils.trimTransparentPadding(cutout);
    }

    final outputPath = await _storage.finalPath(id);
    await TransparentPngUtils.writePng(outputPath, cutout);
    final thumbPath = await _thumbnailGenerator.generate(
      id: id,
      sourceImagePath: outputPath,
    );

    return StickerProcessResult(
      stickerImagePath: outputPath,
      thumbnailPath: thumbPath,
      maskImagePath: updatedMaskPath,
      originalWidth: source.width,
      originalHeight: source.height,
      usedAutoCutout: false,
      processingNote: 'Generated from brush mask.',
      createdAt: DateTime.now(),
    );
  }

  void _applyStroke(img.Image mask, BrushStroke stroke) {
    if (stroke.points.isEmpty) return;
    final radius = math.max(
      2,
      (stroke.radiusNormalized * math.max(mask.width, mask.height)).round(),
    );
    for (var i = 0; i < stroke.points.length; i++) {
      _stamp(mask, stroke.points[i], radius, stroke.restore);
      if (i == 0) continue;
      _connect(
        mask,
        stroke.points[i - 1],
        stroke.points[i],
        radius,
        stroke.restore,
      );
    }
  }

  void _connect(
    img.Image mask,
    StickerPoint from,
    StickerPoint to,
    int radius,
    bool restore,
  ) {
    final x1 = from.xNormalized * (mask.width - 1);
    final y1 = from.yNormalized * (mask.height - 1);
    final x2 = to.xNormalized * (mask.width - 1);
    final y2 = to.yNormalized * (mask.height - 1);
    final distance = math.max((x2 - x1).abs(), (y2 - y1).abs()).ceil();
    for (var i = 0; i <= distance; i++) {
      final t = distance == 0 ? 0.0 : i / distance;
      _stamp(
        mask,
        StickerPoint(
          xNormalized: (x1 + (x2 - x1) * t) / (mask.width - 1),
          yNormalized: (y1 + (y2 - y1) * t) / (mask.height - 1),
        ),
        radius,
        restore,
      );
    }
  }

  void _stamp(img.Image mask, StickerPoint point, int radius, bool restore) {
    final cx = (point.xNormalized.clamp(0, 1) * (mask.width - 1)).round();
    final cy = (point.yNormalized.clamp(0, 1) * (mask.height - 1)).round();
    final value = restore ? 255 : 0;

    for (var y = cy - radius; y <= cy + radius; y++) {
      for (var x = cx - radius; x <= cx + radius; x++) {
        if (x < 0 || x >= mask.width || y < 0 || y >= mask.height) continue;
        if ((x - cx) * (x - cx) + (y - cy) * (y - cy) > radius * radius) {
          continue;
        }
        mask.setPixelRgba(x, y, value, value, value, 255);
      }
    }
  }
}
