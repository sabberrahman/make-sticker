class StickerProcessResult {
  const StickerProcessResult({
    required this.stickerImagePath,
    required this.thumbnailPath,
    required this.originalWidth,
    required this.originalHeight,
    required this.usedAutoCutout,
    required this.createdAt,
    this.maskImagePath,
    this.polygonPoints,
    this.processingNote,
  });

  final String stickerImagePath;
  final String thumbnailPath;
  final String? maskImagePath;
  final List<StickerPoint>? polygonPoints;
  final int originalWidth;
  final int originalHeight;
  final bool usedAutoCutout;
  final String? processingNote;
  final DateTime createdAt;
}

class StickerStyle {
  const StickerStyle({
    this.borderEnabled = true,
    this.borderColorArgb = 0xFFFFFFFF,
    this.borderWidth = 10,
    this.edgeFeather = 0,
    this.trimTransparentPadding = true,
  });

  final bool borderEnabled;
  final int borderColorArgb;
  final double borderWidth;
  final double edgeFeather;
  final bool trimTransparentPadding;

  StickerStyle copyWith({
    bool? borderEnabled,
    int? borderColorArgb,
    double? borderWidth,
    double? edgeFeather,
    bool? trimTransparentPadding,
  }) {
    return StickerStyle(
      borderEnabled: borderEnabled ?? this.borderEnabled,
      borderColorArgb: borderColorArgb ?? this.borderColorArgb,
      borderWidth: borderWidth ?? this.borderWidth,
      edgeFeather: edgeFeather ?? this.edgeFeather,
      trimTransparentPadding:
          trimTransparentPadding ?? this.trimTransparentPadding,
    );
  }
}

class StickerPoint {
  const StickerPoint({required this.xNormalized, required this.yNormalized});

  final double xNormalized;
  final double yNormalized;

  Map<String, dynamic> toJson() {
    return {'x': xNormalized, 'y': yNormalized};
  }

  factory StickerPoint.fromJson(Map<String, dynamic> json) {
    return StickerPoint(
      xNormalized: (json['x'] as num).toDouble(),
      yNormalized: (json['y'] as num).toDouble(),
    );
  }
}

abstract class StickerProcessor {
  Future<StickerProcessResult> process({
    required String inputImagePath,
    StickerStyle style = const StickerStyle(),
  });
}
