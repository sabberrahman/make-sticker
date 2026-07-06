import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/image/sticker_processor.dart';
import '../../stickers/data/sticker_entry.dart';
import '../../stickers/providers/sticker_providers.dart';
import 'sticker_draft.dart';

class StickerReviewPage extends ConsumerStatefulWidget {
  const StickerReviewPage({super.key, required this.draft});

  final StickerDraft draft;

  @override
  ConsumerState<StickerReviewPage> createState() => _StickerReviewPageState();
}

class _StickerReviewPageState extends ConsumerState<StickerReviewPage> {
  bool _isSaving = false;
  late final TextEditingController _titleController;
  StickerStyle _style = const StickerStyle();

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.draft.title);
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final file = File(widget.draft.stickerImagePath);

    return Scaffold(
      backgroundColor: const Color(0xFFFFFAF5),
      appBar: AppBar(
        leadingWidth: 104,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
          child: _SoftButton(label: 'Cancel', onPressed: () => context.go('/')),
        ),
        centerTitle: true,
        title: const Text('Add Sticker'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16, top: 8, bottom: 8),
            child: _SoftButton(
              label: 'Save',
              onPressed: _isSaving ? null : _saveSticker,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 120),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Photo',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(color: const Color(0xFF7F7A74)),
                        ),
                        const Spacer(),
                        const Text('Cutout'),
                        const SizedBox(width: 10),
                        Switch(
                          value: widget.draft.usedAutoCutout,
                          activeThumbColor: const Color(0xFFD85D49),
                          onChanged: null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 260,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: file.existsSync()
                            ? Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Image.file(
                                    file,
                                    fit: BoxFit.contain,
                                    width: 220,
                                  ),
                                  Positioned(
                                    right: -10,
                                    top: -8,
                                    child: DecoratedBox(
                                      decoration: const BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Color(0x22000000),
                                            blurRadius: 12,
                                            offset: Offset(0, 5),
                                          ),
                                        ],
                                      ),
                                      child: IconButton(
                                        onPressed: () => context.go('/capture'),
                                        icon: const Icon(Icons.close),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : const Icon(Icons.broken_image_outlined, size: 48),
                      ),
                    ),
                    const SizedBox(height: 22),
                    _InfoRow(
                      icon: Icons.calendar_month_outlined,
                      title: DateFormat(
                        'EEE, MMM d',
                      ).format(widget.draft.createdAt),
                      subtitle: DateFormat.jm().format(widget.draft.createdAt),
                    ),
                    const SizedBox(height: 16),
                    _InfoRow(
                      icon: Icons.location_pin,
                      title: 'Location',
                      subtitle: 'optional',
                      trailing: const Icon(
                        Icons.search,
                        color: Color(0xFF9E7040),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Name (Optional)',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: const Color(0xFF7F7A74),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: const BorderSide(
                            color: Color(0xFFE7E1DC),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: const BorderSide(
                            color: Color(0xFFE7E1DC),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    _StylePanel(
                      style: _style,
                      onChanged: (style) => setState(() => _style = style),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _isSaving ? null : _saveSticker,
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Looks good'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _isSaving
                          ? null
                          : () => context.go('/editor', extra: widget.draft),
                      icon: const Icon(Icons.gesture_outlined),
                      label: const Text('Edit cutout'),
                    ),
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed: _isSaving
                          ? null
                          : () => context.go('/capture'),
                      icon: const Icon(Icons.refresh_outlined),
                      label: const Text('Retake'),
                    ),
                    if (widget.draft.processingNote != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        widget.draft.processingNote!,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF8D8580),
                        ),
                      ),
                    ],
                    if (_isSaving) ...[
                      const SizedBox(height: 12),
                      const Center(child: CircularProgressIndicator()),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveSticker() async {
    setState(() => _isSaving = true);
    try {
      final draft = widget.draft;
      final entry = StickerEntry(
        id: draft.id,
        originalImagePath: draft.originalImagePath,
        stickerImagePath: draft.stickerImagePath,
        thumbnailPath: draft.thumbnailPath,
        croppedImagePath: draft.croppedImagePath,
        maskImagePath: draft.maskImagePath,
        polygonPoints: draft.polygonPoints,
        usedAutoCutout: draft.usedAutoCutout,
        processingNote: draft.processingNote,
        title: _titleController.text.trim().isEmpty
            ? null
            : _titleController.text.trim(),
        createdAt: draft.createdAt,
        updatedAt: DateTime.now(),
      );
      await ref.read(stickerRepositoryProvider).save(entry);
      ref.invalidate(stickerListProvider);

      if (!mounted) return;
      context.go('/');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Sticker saved')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not save sticker')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class _SoftButton extends StatelessWidget {
  const _SoftButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF9E7040),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      child: Text(label),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE7E1DC)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: const Color(0xFFF6ECE7),
              foregroundColor: const Color(0xFF9E7040),
              child: Icon(icon, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleLarge),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: const Color(0xFFB4ACA6),
                    ),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class _StylePanel extends StatelessWidget {
  const _StylePanel({required this.style, required this.onChanged});

  final StickerStyle style;
  final ValueChanged<StickerStyle> onChanged;

  @override
  Widget build(BuildContext context) {
    const choices = [
      0xFFFFFFFF,
      0xFFFFF2DD,
      0xFF191512,
      0xFF9E7040,
      0xFFD85D49,
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE7E1DC)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: style.borderEnabled,
              onChanged: (value) =>
                  onChanged(style.copyWith(borderEnabled: value)),
              title: const Text('Border'),
            ),
            Slider(
              value: style.borderWidth.clamp(0, 30),
              min: 0,
              max: 30,
              onChanged: (value) =>
                  onChanged(style.copyWith(borderWidth: value)),
            ),
            Row(
              children: [
                for (final color in choices)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () =>
                          onChanged(style.copyWith(borderColorArgb: color)),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(color),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: style.borderColorArgb == color
                                ? const Color(0xFFD85D49)
                                : const Color(0xFFE1DAD4),
                            width: style.borderColorArgb == color ? 3 : 1,
                          ),
                        ),
                        child: const SizedBox(width: 38, height: 38),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
