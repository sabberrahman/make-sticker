import 'dart:convert';
import 'dart:io';

import '../../../core/storage/local_file_storage.dart';
import 'sticker_entry.dart';
import 'sticker_repository.dart';

class LocalStickerRepository implements StickerRepository {
  const LocalStickerRepository(this._storage);

  final LocalFileStorage _storage;

  @override
  Future<List<StickerEntry>> getAll() async {
    final entries = await _readEntries();
    entries.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return entries;
  }

  @override
  Future<StickerEntry?> getById(String id) async {
    final entries = await _readEntries();
    for (final entry in entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  @override
  Future<void> save(StickerEntry entry) async {
    final entries = await _readEntries();
    final index = entries.indexWhere((item) => item.id == entry.id);
    if (index == -1) {
      entries.add(entry);
    } else {
      entries[index] = entry;
    }
    await _writeEntries(entries);
  }

  @override
  Future<void> delete(String id) async {
    final entries = await _readEntries();
    final entry = entries.where((item) => item.id == id).firstOrNull;
    final remaining = entries.where((item) => item.id != id).toList();
    await _writeEntries(remaining);

    if (entry == null) return;
    await _storage.deleteIfExists(entry.originalImagePath);
    await _storage.deleteIfExists(entry.croppedImagePath);
    await _storage.deleteIfExists(entry.stickerImagePath);
    await _storage.deleteIfExists(entry.thumbnailPath);
    await _storage.deleteIfExists(entry.maskImagePath);
  }

  Future<List<StickerEntry>> _readEntries() async {
    final file = await _storage.metadataFile();
    if (!await file.exists()) return [];

    try {
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(StickerEntry.fromJson)
          .toList();
    } on FormatException {
      return [];
    } on FileSystemException {
      return [];
    }
  }

  Future<void> _writeEntries(List<StickerEntry> entries) async {
    final file = await _storage.metadataFile();
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }
    const encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString(
      encoder.convert(entries.map((e) => e.toJson()).toList()),
    );
  }
}
