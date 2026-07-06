import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

class TransparentPngUtils {
  const TransparentPngUtils._();

  static img.Image resizeToMax(img.Image image, int maxDimension) {
    final largestSide = math.max(image.width, image.height);
    if (largestSide <= maxDimension) return image;

    if (image.width >= image.height) {
      return img.copyResize(image, width: maxDimension);
    }
    return img.copyResize(image, height: maxDimension);
  }

  static Future<img.Image> readImage(String path) async {
    final bytes = await File(path).readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw const FileSystemException('Unable to decode image');
    }
    return decoded;
  }

  static Future<void> writePng(String path, img.Image image) async {
    await File(path).writeAsBytes(img.encodePng(image));
  }

  static img.Image applyMask(img.Image source, img.Image mask) {
    final resizedMask =
        mask.width == source.width && mask.height == source.height
        ? mask
        : img.copyResize(mask, width: source.width, height: source.height);
    final output = img.Image(
      width: source.width,
      height: source.height,
      numChannels: 4,
    );

    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        final pixel = source.getPixel(x, y);
        final maskPixel = resizedMask.getPixel(x, y);
        final alpha = maskPixel.r.toInt().clamp(0, 255);
        output.setPixelRgba(x, y, pixel.r, pixel.g, pixel.b, alpha);
      }
    }
    return output;
  }

  static img.Image trimTransparentPadding(img.Image image, {int padding = 10}) {
    var minX = image.width;
    var minY = image.height;
    var maxX = -1;
    var maxY = -1;

    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        if (image.getPixel(x, y).a > 0) {
          minX = math.min(minX, x);
          minY = math.min(minY, y);
          maxX = math.max(maxX, x);
          maxY = math.max(maxY, y);
        }
      }
    }

    if (maxX < minX || maxY < minY) return image;

    minX = math.max(0, minX - padding);
    minY = math.max(0, minY - padding);
    maxX = math.min(image.width - 1, maxX + padding);
    maxY = math.min(image.height - 1, maxY + padding);

    return img.copyCrop(
      image,
      x: minX,
      y: minY,
      width: maxX - minX + 1,
      height: maxY - minY + 1,
    );
  }

  static img.Image solidMask(int width, int height, int value) {
    final mask = img.Image(width: width, height: height, numChannels: 4);
    img.fill(mask, color: img.ColorRgba8(value, value, value, 255));
    return mask;
  }
}
