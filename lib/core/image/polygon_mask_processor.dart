import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

import '../storage/local_file_storage.dart';
import 'sticker_border_renderer.dart';
import 'sticker_processor.dart';
import 'thumbnail_generator.dart';
import 'transparent_png_utils.dart';

class PolygonMaskProcessor {
  const PolygonMaskProcessor(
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
    required List<StickerPoint> polygonPoints,
    StickerStyle style = const StickerStyle(),
  }) async {
    final source = TransparentPngUtils.resizeToMax(
      await TransparentPngUtils.readImage(originalImagePath),
      2048,
    );
    final mask = _polygonMask(source.width, source.height, polygonPoints);
    final maskPath = await _storage.maskPath(id);
    await TransparentPngUtils.writePng(maskPath, mask);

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
      maskImagePath: maskPath,
      polygonPoints: polygonPoints,
      originalWidth: source.width,
      originalHeight: source.height,
      usedAutoCutout: false,
      processingNote: 'Generated from polygon outline.',
      createdAt: DateTime.now(),
    );
  }

  img.Image _polygonMask(
    int width,
    int height,
    List<StickerPoint> polygonPoints,
  ) {
    if (polygonPoints.length < 3) {
      throw const FileSystemException('Polygon needs at least three points');
    }
    final mask = img.Image(width: width, height: height, numChannels: 4);
    final points = polygonPoints
        .map(
          (point) => math.Point<double>(
            point.xNormalized.clamp(0, 1) * (width - 1),
            point.yNormalized.clamp(0, 1) * (height - 1),
          ),
        )
        .toList();

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final inside = _contains(points, x + 0.5, y + 0.5);
        final value = inside ? 255 : 0;
        mask.setPixelRgba(x, y, value, value, value, 255);
      }
    }
    return mask;
  }

  bool _contains(List<math.Point<double>> points, double x, double y) {
    var inside = false;
    for (var i = 0, j = points.length - 1; i < points.length; j = i++) {
      final pi = points[i];
      final pj = points[j];
      final intersects =
          (pi.y > y) != (pj.y > y) &&
          x < (pj.x - pi.x) * (y - pi.y) / (pj.y - pi.y) + pi.x;
      if (intersects) inside = !inside;
    }
    return inside;
  }
}
