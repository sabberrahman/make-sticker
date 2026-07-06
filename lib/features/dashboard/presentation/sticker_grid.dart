import 'package:flutter/material.dart';

import '../../stickers/data/sticker_entry.dart';
import 'sticker_card.dart';

class StickerGrid extends StatelessWidget {
  const StickerGrid({super.key, required this.stickers});

  final List<StickerEntry> stickers;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 0.78,
      ),
      itemCount: stickers.length,
      itemBuilder: (context, index) {
        return StickerCard(sticker: stickers[index]);
      },
    );
  }
}
