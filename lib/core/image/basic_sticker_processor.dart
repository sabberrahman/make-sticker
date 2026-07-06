import 'dart:io';

import 'package:image/image.dart' as img;

import '../storage/local_file_storage.dart';
import 'sticker_processor.dart';
import 'thumbnail_generator.dart';
import 'transparent_png_utils.dart';

class BasicStickerProcessor implements StickerProcessor {
  const BasicStickerProcessor(this._storage, this._thumbnailGenerator);

  final LocalFileStorage _storage;
  final ThumbnailGenerator _thumbnailGenerator;

  @override
  Future<StickerProcessResult> process({
    required String inputImagePath,
    StickerStyle style = const StickerStyle(),
  }) async {
    final bytes = await File(inputImagePath).readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw const FileSystemException('Unable to decode selected image');
    }

    final id = _idFromPath(inputImagePath);
    final resized = TransparentPngUtils.resizeToMax(decoded, 1600);
    final processed = img.adjustColor(
      resized,
      contrast: 1.06,
      saturation: 1.08,
    );

    // TODO: Swap this implementation for background removal through this
    // abstraction, e.g. ONNX/TFLite or a package-backed processor.
    final outputPath = await _storage.finalPath(id);
    await File(outputPath).writeAsBytes(img.encodePng(processed));
    final thumbnailPath = await _thumbnailGenerator.generate(
      id: id,
      sourceImagePath: outputPath,
    );

    return StickerProcessResult(
      stickerImagePath: outputPath,
      thumbnailPath: thumbnailPath,
      originalWidth: resized.width,
      originalHeight: resized.height,
      usedAutoCutout: false,
      processingNote: 'Saved as a rectangular PNG fallback.',
      createdAt: DateTime.now(),
    );
  }

  String _idFromPath(String path) {
    final name = path.split('/').last;
    return name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name;
  }
}
