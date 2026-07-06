import 'sticker_entry.dart';

abstract class StickerRepository {
  Future<List<StickerEntry>> getAll();
  Future<void> save(StickerEntry entry);
  Future<void> delete(String id);
  Future<StickerEntry?> getById(String id);
}
