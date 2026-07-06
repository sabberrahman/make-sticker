import 'dart:math' as math;

import 'package:google_mlkit_selfie_segmentation/google_mlkit_selfie_segmentation.dart';

import 'ml_segmenter.dart';

class MlKitSelfieForegroundSegmenter implements ForegroundSegmenter {
  const MlKitSelfieForegroundSegmenter();

  @override
  Future<SegmentationResult> segment(String imagePath) async {
    final segmenter = SelfieSegmenter(
      mode: SegmenterMode.single,
      enableRawSizeMask: true,
    );

    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final mask = await segmenter.processImage(inputImage);
      if (mask == null) {
        throw StateError('ML Kit selfie segmentation returned no mask');
      }
      final alpha = confidenceMaskToAlpha(mask.confidences);
      final confidence = alpha.isEmpty ? 0.0 : alpha.reduce(math.max) / 255.0;
      return SegmentationResult(
        width: mask.width,
        height: mask.height,
        alphaMask: alpha,
        confidence: confidence,
        note: 'ML Kit selfie segmentation',
      );
    } finally {
      await segmenter.close();
    }
  }

  static List<int> confidenceMaskToAlpha(List<double> confidences) {
    return List<int>.generate(confidences.length, (index) {
      return (confidences[index].clamp(0.0, 1.0) * 255).round();
    });
  }
}
