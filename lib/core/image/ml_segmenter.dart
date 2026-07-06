class SegmentationResult {
  const SegmentationResult({
    required this.width,
    required this.height,
    required this.alphaMask,
    required this.confidence,
    this.note,
  });

  final int width;
  final int height;
  final List<int> alphaMask;
  final double confidence;
  final String? note;

  bool get hasValidSize =>
      width > 0 && height > 0 && alphaMask.length == width * height;
}

abstract class ForegroundSegmenter {
  Future<SegmentationResult> segment(String imagePath);
}
