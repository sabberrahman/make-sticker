import 'dart:math' as math;

import 'package:image/image.dart' as img;

import 'sticker_processor.dart';

class StickerBorderRenderer {
  const StickerBorderRenderer();

  img.Image render(img.Image cutout, StickerStyle style) {
    if (!style.borderEnabled || style.borderWidth <= 0) return cutout;

    final radius = style.borderWidth.round().clamp(1, 80);
    final width = cutout.width + radius * 2;
    final height = cutout.height + radius * 2;
    final expanded = img.Image(width: width, height: height, numChannels: 4);
    img.fill(expanded, color: img.ColorRgba8(0, 0, 0, 0));
    final originalAlpha = List<int>.filled(width * height, 0);
    final dilatedAlpha = List<int>.filled(width * height, 0);

    for (var y = 0; y < cutout.height; y++) {
      for (var x = 0; x < cutout.width; x++) {
        final alpha = cutout.getPixel(x, y).a.toInt();
        originalAlpha[(y + radius) * width + x + radius] = alpha;
      }
    }

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        var maxAlpha = 0;
        for (var dy = -radius; dy <= radius; dy++) {
          for (var dx = -radius; dx <= radius; dx++) {
            if (dx * dx + dy * dy > radius * radius) continue;
            final sx = x + dx;
            final sy = y + dy;
            if (sx < 0 || sx >= width || sy < 0 || sy >= height) continue;
            maxAlpha = math.max(maxAlpha, originalAlpha[sy * width + sx]);
          }
        }
        dilatedAlpha[y * width + x] = maxAlpha;
      }
    }

    final a = (style.borderColorArgb >> 24) & 0xFF;
    final r = (style.borderColorArgb >> 16) & 0xFF;
    final g = (style.borderColorArgb >> 8) & 0xFF;
    final b = style.borderColorArgb & 0xFF;

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final index = y * width + x;
        final borderAlpha = (dilatedAlpha[index] - originalAlpha[index]).clamp(
          0,
          255,
        );
        if (borderAlpha > 0) {
          expanded.setPixelRgba(x, y, r, g, b, (borderAlpha * a / 255).round());
        }
      }
    }

    for (var y = 0; y < cutout.height; y++) {
      for (var x = 0; x < cutout.width; x++) {
        final pixel = cutout.getPixel(x, y);
        if (pixel.a <= 0) continue;
        expanded.setPixelRgba(
          x + radius,
          y + radius,
          pixel.r,
          pixel.g,
          pixel.b,
          pixel.a,
        );
      }
    }

    return expanded;
  }
}
