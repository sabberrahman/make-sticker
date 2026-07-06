import 'dart:collection';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

class MaskPostProcessResult {
  const MaskPostProcessResult({
    required this.mask,
    required this.confidence,
    required this.isUsable,
    required this.note,
  });

  final img.Image mask;
  final double confidence;
  final bool isUsable;
  final String note;
}

class MaskPostProcessor {
  const MaskPostProcessor({
    this.threshold = 128,
    this.minimumForegroundRatio = 0.01,
    this.maximumForegroundRatio = 0.85,
  });

  final int threshold;
  final double minimumForegroundRatio;
  final double maximumForegroundRatio;

  MaskPostProcessResult process({
    required List<int> alphaMask,
    required int width,
    required int height,
    double segmenterConfidence = 1,
  }) {
    if (width <= 0 || height <= 0 || alphaMask.length != width * height) {
      return _empty(width, height, 'Invalid segmentation mask');
    }

    var binary = List<bool>.generate(
      alphaMask.length,
      (index) => alphaMask[index].clamp(0, 255) >= threshold,
    );
    binary = _keepBestComponent(binary, width, height);
    if (!binary.any((value) => value)) {
      return _empty(width, height, 'No foreground object found');
    }

    binary = _fillHoles(binary, width, height);
    binary = _erode(_dilate(binary, width, height), width, height);
    binary = _removeSmallComponents(binary, width, height);
    final stats = _stats(binary, width, height);
    final mask = _feather(binary, width, height);
    final quality = _quality(stats, width, height, segmenterConfidence);
    final usable =
        quality >= 0.36 &&
        stats.ratio >= minimumForegroundRatio &&
        stats.ratio <= maximumForegroundRatio &&
        stats.area > math.max(16, width * height * 0.006) &&
        !_touchesEveryBorder(stats, width, height) &&
        !_looksRectangular(stats, binary, width);

    final note = usable
        ? quality >= 0.7
              ? 'Auto cutout completed on device.'
              : 'Auto cutout may need cleanup.'
        : 'Auto cutout confidence was too low.';

    return MaskPostProcessResult(
      mask: mask,
      confidence: quality,
      isUsable: usable,
      note: note,
    );
  }

  MaskPostProcessResult _empty(int width, int height, String note) {
    return MaskPostProcessResult(
      mask: img.Image(
        width: math.max(1, width),
        height: math.max(1, height),
        numChannels: 4,
      ),
      confidence: 0,
      isUsable: false,
      note: note,
    );
  }

  List<bool> _keepBestComponent(List<bool> binary, int width, int height) {
    final components = _components(binary, width, height);
    if (components.isEmpty) return binary;
    final centerX = (width - 1) / 2;
    final centerY = (height - 1) / 2;
    components.sort((a, b) {
      final scoreA = a.area - _centerDistancePenalty(a, centerX, centerY);
      final scoreB = b.area - _centerDistancePenalty(b, centerX, centerY);
      return scoreB.compareTo(scoreA);
    });
    final keep = components.first.indexes.toSet();
    return List<bool>.generate(binary.length, keep.contains);
  }

  List<bool> _removeSmallComponents(List<bool> binary, int width, int height) {
    final components = _components(binary, width, height);
    if (components.isEmpty) return binary;
    final largest = components.map((c) => c.area).reduce(math.max);
    final minimum = math.max(4, (largest * 0.025).round());
    final keep = <int>{};
    for (final component in components) {
      if (component.area >= minimum) keep.addAll(component.indexes);
    }
    return List<bool>.generate(binary.length, keep.contains);
  }

  List<_Component> _components(List<bool> binary, int width, int height) {
    final seen = List<bool>.filled(binary.length, false);
    final components = <_Component>[];
    for (var i = 0; i < binary.length; i++) {
      if (!binary[i] || seen[i]) continue;
      final indexes = <int>[];
      final queue = Queue<int>()..add(i);
      seen[i] = true;
      var minX = width;
      var minY = height;
      var maxX = 0;
      var maxY = 0;
      while (queue.isNotEmpty) {
        final current = queue.removeFirst();
        indexes.add(current);
        final x = current % width;
        final y = current ~/ width;
        minX = math.min(minX, x);
        minY = math.min(minY, y);
        maxX = math.max(maxX, x);
        maxY = math.max(maxY, y);
        void visit(int nx, int ny) {
          if (nx < 0 || ny < 0 || nx >= width || ny >= height) return;
          final next = ny * width + nx;
          if (!binary[next] || seen[next]) return;
          seen[next] = true;
          queue.add(next);
        }

        visit(x - 1, y);
        visit(x + 1, y);
        visit(x, y - 1);
        visit(x, y + 1);
      }
      components.add(
        _Component(
          indexes: indexes,
          minX: minX,
          minY: minY,
          maxX: maxX,
          maxY: maxY,
        ),
      );
    }
    return components;
  }

  List<bool> _fillHoles(List<bool> binary, int width, int height) {
    final outside = List<bool>.filled(binary.length, false);
    final queue = Queue<int>();
    void seed(int x, int y) {
      final index = y * width + x;
      if (binary[index] || outside[index]) return;
      outside[index] = true;
      queue.add(index);
    }

    for (var x = 0; x < width; x++) {
      seed(x, 0);
      seed(x, height - 1);
    }
    for (var y = 0; y < height; y++) {
      seed(0, y);
      seed(width - 1, y);
    }
    while (queue.isNotEmpty) {
      final current = queue.removeFirst();
      final x = current % width;
      final y = current ~/ width;
      for (final delta in const [
        [-1, 0],
        [1, 0],
        [0, -1],
        [0, 1],
      ]) {
        final nx = x + delta[0];
        final ny = y + delta[1];
        if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
        final next = ny * width + nx;
        if (binary[next] || outside[next]) continue;
        outside[next] = true;
        queue.add(next);
      }
    }
    return List<bool>.generate(
      binary.length,
      (index) => binary[index] || !outside[index],
    );
  }

  List<bool> _dilate(List<bool> binary, int width, int height) {
    return List<bool>.generate(binary.length, (index) {
      final x = index % width;
      final y = index ~/ width;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx;
          final ny = y + dy;
          if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
          if (binary[ny * width + nx]) return true;
        }
      }
      return false;
    });
  }

  List<bool> _erode(List<bool> binary, int width, int height) {
    return List<bool>.generate(binary.length, (index) {
      final x = index % width;
      final y = index ~/ width;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx;
          final ny = y + dy;
          if (nx < 0 || ny < 0 || nx >= width || ny >= height) return false;
          if (!binary[ny * width + nx]) return false;
        }
      }
      return true;
    });
  }

  img.Image _feather(List<bool> binary, int width, int height) {
    final mask = img.Image(width: width, height: height, numChannels: 4);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final index = y * width + x;
        if (!binary[index]) {
          mask.setPixelRgba(x, y, 0, 0, 0, 255);
          continue;
        }
        var neighbors = 0;
        for (var dy = -1; dy <= 1; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            final nx = x + dx;
            final ny = y + dy;
            if (nx < 0 || ny < 0 || nx >= width || ny >= height) continue;
            if (binary[ny * width + nx]) neighbors++;
          }
        }
        final value = neighbors >= 9 ? 255 : 176 + neighbors * 8;
        mask.setPixelRgba(
          x,
          y,
          value.clamp(0, 255),
          value.clamp(0, 255),
          value.clamp(0, 255),
          255,
        );
      }
    }
    return img.gaussianBlur(mask, radius: 1);
  }

  _MaskStats _stats(List<bool> binary, int width, int height) {
    var minX = width;
    var minY = height;
    var maxX = -1;
    var maxY = -1;
    var area = 0;
    for (var i = 0; i < binary.length; i++) {
      if (!binary[i]) continue;
      final x = i % width;
      final y = i ~/ width;
      area++;
      minX = math.min(minX, x);
      minY = math.min(minY, y);
      maxX = math.max(maxX, x);
      maxY = math.max(maxY, y);
    }
    return _MaskStats(
      area: area,
      ratio: area / (width * height),
      minX: minX,
      minY: minY,
      maxX: maxX,
      maxY: maxY,
    );
  }

  double _quality(_MaskStats stats, int width, int height, double confidence) {
    if (stats.area == 0) return 0;
    var score = confidence.clamp(0, 1).toDouble();
    if (stats.ratio < minimumForegroundRatio ||
        stats.ratio > maximumForegroundRatio) {
      score *= 0.2;
    }
    if (_touchesEveryBorder(stats, width, height)) score *= 0.35;
    if (_looksRectangular(stats, null, width)) score *= 0.65;
    return score;
  }

  bool _touchesEveryBorder(_MaskStats stats, int width, int height) {
    return stats.minX <= 0 &&
        stats.minY <= 0 &&
        stats.maxX >= width - 1 &&
        stats.maxY >= height - 1;
  }

  bool _looksRectangular(_MaskStats stats, List<bool>? binary, int width) {
    if (stats.area == 0) return false;
    final boxArea =
        (stats.maxX - stats.minX + 1) * (stats.maxY - stats.minY + 1);
    if (boxArea <= 0) return false;
    return stats.area / boxArea > 0.96;
  }

  double _centerDistancePenalty(
    _Component component,
    double centerX,
    double centerY,
  ) {
    final dx = component.centerX - centerX;
    final dy = component.centerY - centerY;
    return math.sqrt(dx * dx + dy * dy) * 2;
  }
}

class _Component {
  const _Component({
    required this.indexes,
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  final List<int> indexes;
  final int minX;
  final int minY;
  final int maxX;
  final int maxY;

  int get area => indexes.length;
  double get centerX => (minX + maxX) / 2;
  double get centerY => (minY + maxY) / 2;
}

class _MaskStats {
  const _MaskStats({
    required this.area,
    required this.ratio,
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  final int area;
  final double ratio;
  final int minX;
  final int minY;
  final int maxX;
  final int maxY;
}
