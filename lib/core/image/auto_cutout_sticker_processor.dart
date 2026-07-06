// ignore_for_file: prefer_initializing_formals

import 'dart:io';

import 'package:image/image.dart' as img;

import '../storage/local_file_storage.dart';
import 'basic_sticker_processor.dart';
import 'mask_post_processor.dart';
import 'ml_segmenter.dart';
import 'sticker_border_renderer.dart';
import 'sticker_processor.dart';
import 'tflite_foreground_segmenter.dart';
import 'thumbnail_generator.dart';
import 'transparent_png_utils.dart';

class AutoCutoutStickerProcessor implements StickerProcessor {
  const AutoCutoutStickerProcessor(
    this._storage,
    this._thumbnailGenerator, {
    ForegroundSegmenter? segmenter,
    MaskPostProcessor postProcessor = const MaskPostProcessor(),
    BasicStickerProcessor? fallback,
    StickerBorderRenderer borderRenderer = const StickerBorderRenderer(),
  }) : _segmenter = segmenter,
       _postProcessor = postProcessor,
       _fallback = fallback,
       _borderRenderer = borderRenderer;

  final LocalFileStorage _storage;
  final ThumbnailGenerator _thumbnailGenerator;
  final ForegroundSegmenter? _segmenter;
  final MaskPostProcessor _postProcessor;
  final BasicStickerProcessor? _fallback;
  final StickerBorderRenderer _borderRenderer;

  @override
  Future<StickerProcessResult> process({
    required String inputImagePath,
    StickerStyle style = const StickerStyle(),
  }) async {
    try {
      final id = _idFromPath(inputImagePath);
      final source = TransparentPngUtils.resizeToMax(
        await TransparentPngUtils.readImage(inputImagePath),
        2048,
      );
      final segmenter = _segmenter ?? TfliteForegroundSegmenter();
      final segmentation = await segmenter.segment(inputImagePath);
      if (!segmentation.hasValidSize || segmentation.confidence < 0.18) {
        throw const FileSystemException('Invalid ML foreground mask');
      }

      final processedMask = _postProcessor.process(
        alphaMask: segmentation.alphaMask,
        width: segmentation.width,
        height: segmentation.height,
        segmenterConfidence: segmentation.confidence,
      );
      if (!processedMask.isUsable) {
        throw FileSystemException(processedMask.note);
      }

      var sourceSizedMask = img.copyResize(
        processedMask.mask,
        width: source.width,
        height: source.height,
        interpolation: img.Interpolation.linear,
      );
      sourceSizedMask = img.gaussianBlur(sourceSizedMask, radius: 1);

      final maskPath = await _storage.maskPath(id);
      await TransparentPngUtils.writePng(maskPath, sourceSizedMask);

      var cutout = TransparentPngUtils.applyMask(source, sourceSizedMask);
      if (style.trimTransparentPadding) {
        cutout = TransparentPngUtils.trimTransparentPadding(cutout);
      }
      cutout = _borderRenderer.render(cutout, style);

      final outputPath = await _storage.finalPath(id);
      await TransparentPngUtils.writePng(outputPath, cutout);
      final thumbnailPath = await _thumbnailGenerator.generate(
        id: id,
        sourceImagePath: outputPath,
      );

      return StickerProcessResult(
        stickerImagePath: outputPath,
        thumbnailPath: thumbnailPath,
        maskImagePath: maskPath,
        polygonPoints: _initialPolygon(),
        originalWidth: source.width,
        originalHeight: source.height,
        usedAutoCutout: true,
        processingNote: _note(processedMask, segmentation.note),
        createdAt: DateTime.now(),
      );
    } catch (error) {
      return _fallbackResult(
        inputImagePath: inputImagePath,
        style: style,
        error: error,
      );
    }
  }

  Future<StickerProcessResult> _fallbackResult({
    required String inputImagePath,
    required StickerStyle style,
    required Object error,
  }) async {
    final fallback =
        _fallback ?? BasicStickerProcessor(_storage, _thumbnailGenerator);
    final result = await fallback.process(
      inputImagePath: inputImagePath,
      style: style.copyWith(borderEnabled: false),
    );
    return StickerProcessResult(
      stickerImagePath: result.stickerImagePath,
      thumbnailPath: result.thumbnailPath,
      originalWidth: result.originalWidth,
      originalHeight: result.originalHeight,
      usedAutoCutout: false,
      processingNote: 'Auto cutout fallback: $error',
      createdAt: result.createdAt,
    );
  }

  String _note(MaskPostProcessResult result, String? segmenterNote) {
    final percent = (result.confidence * 100).round();
    final prefix = result.note;
    if (segmenterNote == null || segmenterNote.isEmpty) {
      return '$prefix Confidence $percent%.';
    }
    return '$prefix Confidence $percent%. $segmenterNote.';
  }

  List<StickerPoint> _initialPolygon() {
    return const [
      StickerPoint(xNormalized: 0.2, yNormalized: 0.12),
      StickerPoint(xNormalized: 0.8, yNormalized: 0.12),
      StickerPoint(xNormalized: 0.9, yNormalized: 0.5),
      StickerPoint(xNormalized: 0.78, yNormalized: 0.9),
      StickerPoint(xNormalized: 0.22, yNormalized: 0.9),
      StickerPoint(xNormalized: 0.1, yNormalized: 0.5),
    ];
  }

  String _idFromPath(String path) {
    final name = path.split('/').last;
    return name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name;
  }
}
