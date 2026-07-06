import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../stickers/providers/sticker_providers.dart';
import '../../sticker_review/presentation/sticker_draft.dart';

class ProcessingStickerInput {
  const ProcessingStickerInput({
    required this.id,
    required this.originalImagePath,
  });

  final String id;
  final String originalImagePath;
}

class ProcessingStickerPage extends ConsumerStatefulWidget {
  const ProcessingStickerPage({super.key, required this.input});

  final ProcessingStickerInput input;

  @override
  ConsumerState<ProcessingStickerPage> createState() =>
      _ProcessingStickerPageState();
}

class _ProcessingStickerPageState extends ConsumerState<ProcessingStickerPage> {
  static const _stages = [
    'Preparing image',
    'Finding main object',
    'Removing background',
    'Cleaning edges',
    'Creating sticker',
    'Saving preview',
  ];

  Timer? _timer;
  int _stageIndex = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 850), (_) {
      if (!mounted || _stageIndex >= _stages.length - 1) return;
      setState(() => _stageIndex++);
    });
    unawaited(_process());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final imageFile = File(widget.input.originalImagePath);
    return Scaffold(
      backgroundColor: const Color(0xFFFFFAF5),
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.go('/'),
          icon: const Icon(Icons.close),
        ),
        title: const Text('Making Sticker'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE7E1DC)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: imageFile.existsSync()
                              ? Image.file(imageFile, fit: BoxFit.contain)
                              : const Icon(
                                  Icons.image_outlined,
                                  size: 72,
                                  color: Color(0xFFD85D49),
                                ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  ...List.generate(_stages.length, (index) {
                    final active = index == _stageIndex;
                    final done = index < _stageIndex;
                    return _StageRow(
                      label: _stages[index],
                      active: active,
                      done: done,
                    );
                  }),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFFD85D49),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/capture'),
                      icon: const Icon(Icons.refresh_outlined),
                      label: const Text('Choose another photo'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _process() async {
    try {
      final result = await ref
          .read(stickerProcessorProvider)
          .process(inputImagePath: widget.input.originalImagePath);
      final now = DateTime.now();
      if (!mounted) return;
      setState(() => _stageIndex = _stages.length - 1);
      context.go(
        '/review',
        extra: StickerDraft(
          id: widget.input.id,
          originalImagePath: widget.input.originalImagePath,
          stickerImagePath: result.stickerImagePath,
          thumbnailPath: result.thumbnailPath,
          maskImagePath: result.maskImagePath,
          polygonPoints: result.polygonPoints,
          usedAutoCutout: result.usedAutoCutout,
          processingNote: result.processingNote,
          createdAt: now,
          updatedAt: now,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      _timer?.cancel();
      setState(() => _error = 'Could not create sticker preview');
    }
  }
}

class _StageRow extends StatelessWidget {
  const _StageRow({
    required this.label,
    required this.active,
    required this.done,
  });

  final String label;
  final bool active;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final color = done || active
        ? const Color(0xFFD85D49)
        : const Color(0xFFB9AEA7);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: done
                ? Icon(Icons.check_circle, color: color, size: 22)
                : active
                ? const CircularProgressIndicator(strokeWidth: 2.5)
                : Icon(Icons.radio_button_unchecked, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: color,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
