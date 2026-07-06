import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/image/auto_cutout_sticker_processor.dart';
import '../../../core/image/brush_mask_processor.dart';
import '../../../core/image/ml_segmenter.dart';
import '../../../core/image/mlkit_selfie_foreground_segmenter.dart';
import '../../../core/image/polygon_mask_processor.dart';
import '../../../core/image/sticker_processor.dart';
import '../../../core/image/tflite_foreground_segmenter.dart';
import '../../../core/image/thumbnail_generator.dart';
import '../../../core/storage/local_file_storage.dart';
import '../data/local_sticker_repository.dart';
import '../data/sticker_entry.dart';
import '../data/sticker_repository.dart';

final localFileStorageProvider = Provider<LocalFileStorage>((ref) {
  return LocalFileStorage();
});

final stickerProcessorProvider = Provider<StickerProcessor>((ref) {
  return AutoCutoutStickerProcessor(
    ref.watch(localFileStorageProvider),
    ref.watch(thumbnailGeneratorProvider),
    segmenter: _foregroundSegmenter(),
  );
});

ForegroundSegmenter _foregroundSegmenter() {
  if (defaultTargetPlatform == TargetPlatform.android) {
    return const MlKitSelfieForegroundSegmenter();
  }
  return TfliteForegroundSegmenter();
}

final thumbnailGeneratorProvider = Provider<ThumbnailGenerator>((ref) {
  return ThumbnailGenerator(ref.watch(localFileStorageProvider));
});

final polygonMaskProcessorProvider = Provider<PolygonMaskProcessor>((ref) {
  return PolygonMaskProcessor(
    ref.watch(localFileStorageProvider),
    ref.watch(thumbnailGeneratorProvider),
  );
});

final brushMaskProcessorProvider = Provider<BrushMaskProcessor>((ref) {
  return BrushMaskProcessor(
    ref.watch(localFileStorageProvider),
    ref.watch(thumbnailGeneratorProvider),
  );
});

final stickerRepositoryProvider = Provider<StickerRepository>((ref) {
  return LocalStickerRepository(ref.watch(localFileStorageProvider));
});

final stickerListProvider = FutureProvider<List<StickerEntry>>((ref) {
  return ref.watch(stickerRepositoryProvider).getAll();
});
