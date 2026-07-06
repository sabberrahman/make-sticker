import 'dart:io';

import 'package:image/image.dart' as img;

import '../storage/local_file_storage.dart';

class ThumbnailGenerator {
  const ThumbnailGenerator(this._storage);

  final LocalFileStorage _storage;

  Future<String> generate({
    required String id,
    required String sourceImagePath,
  }) async {
    final bytes = await File(sourceImagePath).readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw const FileSystemException('Unable to decode sticker image');
    }

    final thumbnail = decoded.width >= decoded.height
        ? img.copyResize(decoded, width: 300)
        : img.copyResize(decoded, height: 300);

    final outputPath = await _storage.thumbnailPath(id);
    await File(outputPath).writeAsBytes(img.encodePng(thumbnail));
    return outputPath;
  }
}
