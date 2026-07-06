import '../../../core/image/sticker_processor.dart';

class StickerDraft {
  const StickerDraft({
    required this.id,
    required this.originalImagePath,
    required this.stickerImagePath,
    required this.thumbnailPath,
    required this.createdAt,
    required this.updatedAt,
    this.croppedImagePath,
    this.maskImagePath,
    this.polygonPoints,
    this.usedAutoCutout = false,
    this.processingNote,
    this.title,
  });

  final String id;
  final String originalImagePath;
  final String stickerImagePath;
  final String thumbnailPath;
  final String? croppedImagePath;
  final String? maskImagePath;
  final List<StickerPoint>? polygonPoints;
  final bool usedAutoCutout;
  final String? processingNote;
  final String? title;
  final DateTime createdAt;
  final DateTime updatedAt;

  StickerDraft copyWith({
    String? stickerImagePath,
    String? thumbnailPath,
    String? croppedImagePath,
    String? maskImagePath,
    List<StickerPoint>? polygonPoints,
    bool? usedAutoCutout,
    String? processingNote,
    String? title,
    DateTime? updatedAt,
  }) {
    return StickerDraft(
      id: id,
      originalImagePath: originalImagePath,
      stickerImagePath: stickerImagePath ?? this.stickerImagePath,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      croppedImagePath: croppedImagePath ?? this.croppedImagePath,
      maskImagePath: maskImagePath ?? this.maskImagePath,
      polygonPoints: polygonPoints ?? this.polygonPoints,
      usedAutoCutout: usedAutoCutout ?? this.usedAutoCutout,
      processingNote: processingNote ?? this.processingNote,
      title: title ?? this.title,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
