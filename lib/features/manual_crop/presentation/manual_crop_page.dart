import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_cropper/image_cropper.dart';

import '../../stickers/providers/sticker_providers.dart';
import '../../sticker_review/presentation/sticker_draft.dart';

class ManualCropPage extends ConsumerStatefulWidget {
  const ManualCropPage({super.key, required this.draft});

  final StickerDraft draft;

  @override
  ConsumerState<ManualCropPage> createState() => _ManualCropPageState();
}

class _ManualCropPageState extends ConsumerState<ManualCropPage> {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _crop());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Adjust Crop')),
      body: const SafeArea(child: Center(child: CircularProgressIndicator())),
    );
  }

  Future<void> _crop() async {
    try {
      final cropped = await ImageCropper().cropImage(
        sourcePath: widget.draft.originalImagePath,
        compressFormat: ImageCompressFormat.jpg,
        compressQuality: 94,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Adjust crop',
            toolbarColor: const Color(0xFFFFFAF5),
            toolbarWidgetColor: const Color(0xFF2E2520),
            activeControlsWidgetColor: const Color(0xFFB86B4B),
            backgroundColor: const Color(0xFFFFFAF5),
            lockAspectRatio: false,
          ),
          IOSUiSettings(title: 'Adjust crop'),
        ],
      );

      if (cropped == null) {
        if (!mounted) return;
        context.go('/review', extra: widget.draft);
        return;
      }

      final storage = ref.read(localFileStorageProvider);
      final croppedPath = await storage.saveCroppedFromPath(
        sourcePath: cropped.path,
        id: widget.draft.id,
      );
      final result = await ref
          .read(stickerProcessorProvider)
          .process(inputImagePath: croppedPath);

      final updatedDraft = widget.draft.copyWith(
        croppedImagePath: croppedPath,
        stickerImagePath: result.stickerImagePath,
        thumbnailPath: result.thumbnailPath,
        maskImagePath: result.maskImagePath,
        polygonPoints: result.polygonPoints,
        usedAutoCutout: result.usedAutoCutout,
        processingNote: result.processingNote,
        updatedAt: DateTime.now(),
      );

      if (!mounted) return;
      context.go('/review', extra: updatedDraft);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not crop sticker')));
      context.go('/review', extra: widget.draft);
    }
  }
}
