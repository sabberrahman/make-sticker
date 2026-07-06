import 'dart:io';

import 'package:path_provider/path_provider.dart';

class LocalFileStorage {
  Future<Directory> get stickersDirectory async {
    final docs = await getApplicationDocumentsDirectory();
    final directory = Directory('${docs.path}/stickers');
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  Future<File> metadataFile() async {
    final root = await stickersDirectory;
    return File('${root.path}/stickers.json');
  }

  Future<String> originalPath(String id) async {
    return _path('original', '$id.jpg');
  }

  Future<String> croppedPath(String id) async {
    return _path('cropped', '$id.jpg');
  }

  Future<String> finalPath(String id) async {
    return _path('final', '$id.png');
  }

  Future<String> thumbnailPath(String id) async {
    return _path('thumb', '$id.png');
  }

  Future<String> maskPath(String id) async {
    return _path('mask', '$id.png');
  }

  Future<String> saveOriginalFromPath({
    required String sourcePath,
    required String id,
  }) async {
    final target = await originalPath(id);
    await File(sourcePath).copy(target);
    return target;
  }

  Future<String> saveCroppedFromPath({
    required String sourcePath,
    required String id,
  }) async {
    final target = await croppedPath(id);
    await File(sourcePath).copy(target);
    return target;
  }

  Future<void> deleteIfExists(String? path) async {
    if (path == null || path.isEmpty) return;
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<String> _path(String folder, String fileName) async {
    final root = await stickersDirectory;
    final directory = Directory('${root.path}/$folder');
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return '${directory.path}/$fileName';
  }
}
