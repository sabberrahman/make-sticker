import '../../../core/image/sticker_processor.dart';

class StickerEntry {
  const StickerEntry({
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

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'originalImagePath': originalImagePath,
      'stickerImagePath': stickerImagePath,
      'thumbnailPath': thumbnailPath,
      'croppedImagePath': croppedImagePath,
      'maskImagePath': maskImagePath,
      'polygonPoints': polygonPoints?.map((point) => point.toJson()).toList(),
      'usedAutoCutout': usedAutoCutout,
      'processingNote': processingNote,
      'title': title,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory StickerEntry.fromJson(Map<String, dynamic> json) {
    return StickerEntry(
      id: json['id'] as String,
      originalImagePath: json['originalImagePath'] as String,
      stickerImagePath: json['stickerImagePath'] as String,
      thumbnailPath: json['thumbnailPath'] as String,
      croppedImagePath: json['croppedImagePath'] as String?,
      maskImagePath: json['maskImagePath'] as String?,
      polygonPoints: (json['polygonPoints'] as List?)
          ?.whereType<Map<String, dynamic>>()
          .map(StickerPoint.fromJson)
          .toList(),
      usedAutoCutout: json['usedAutoCutout'] as bool? ?? false,
      processingNote: json['processingNote'] as String?,
      title: json['title'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}
