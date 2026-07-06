import 'dart:math' as math;

import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import 'ml_segmenter.dart';
import 'transparent_png_utils.dart';

class TfliteForegroundSegmenter implements ForegroundSegmenter {
  TfliteForegroundSegmenter({
    this.assetPath = 'assets/models/u2netp.tflite',
    this.inputSize = 320,
  });

  final String assetPath;
  final int inputSize;
  Interpreter? _interpreter;

  @override
  Future<SegmentationResult> segment(String imagePath) async {
    final source = await TransparentPngUtils.readImage(imagePath);
    final resized = img.copyResize(
      source,
      width: inputSize,
      height: inputSize,
      interpolation: img.Interpolation.linear,
    );
    final input = [
      List.generate(inputSize, (y) {
        return List.generate(inputSize, (x) {
          final pixel = resized.getPixel(x, y);
          return [
            (pixel.r / 255.0 - 0.485) / 0.229,
            (pixel.g / 255.0 - 0.456) / 0.224,
            (pixel.b / 255.0 - 0.406) / 0.225,
          ];
        });
      }),
    ];

    final interpreter = await _loadInterpreter();
    final outputShape = interpreter.getOutputTensor(0).shape;
    final outputHeight = _outputHeight(outputShape);
    final outputWidth = _outputWidth(outputShape);
    final output = [
      List.generate(
        outputHeight,
        (_) => List.generate(outputWidth, (_) => List.filled(1, 0.0)),
      ),
    ];

    interpreter.run(input, output);
    final alpha = _alphaFromOutput(output, outputWidth, outputHeight);
    final confidence = alpha.isEmpty ? 0.0 : alpha.reduce(math.max) / 255.0;
    return SegmentationResult(
      width: outputWidth,
      height: outputHeight,
      alphaMask: alpha,
      confidence: confidence,
      note: 'TFLite foreground segmentation',
    );
  }

  Future<Interpreter> _loadInterpreter() async {
    final cached = _interpreter;
    if (cached != null) return cached;
    final options = InterpreterOptions()..threads = 2;
    final interpreter = await Interpreter.fromAsset(
      assetPath,
      options: options,
    );
    _interpreter = interpreter;
    return interpreter;
  }

  int _outputHeight(List<int> shape) {
    if (shape.length >= 4 && shape[1] > 1) return shape[1];
    if (shape.length >= 4 && shape[2] > 1) return shape[2];
    return inputSize;
  }

  int _outputWidth(List<int> shape) {
    if (shape.length >= 4 && shape[2] > 1 && shape[3] == 1) return shape[2];
    if (shape.length >= 4 && shape[3] > 1) return shape[3];
    return inputSize;
  }

  List<int> _alphaFromOutput(dynamic output, int width, int height) {
    final values = <double>[];
    void collect(dynamic node) {
      if (node is num) {
        values.add(node.toDouble());
      } else if (node is Iterable) {
        for (final child in node) {
          collect(child);
        }
      }
    }

    collect(output);
    if (values.isEmpty) return List<int>.filled(width * height, 0);
    var minValue = values.first;
    var maxValue = values.first;
    for (final value in values) {
      minValue = math.min(minValue, value);
      maxValue = math.max(maxValue, value);
    }
    final range = maxValue - minValue;
    return List<int>.generate(width * height, (index) {
      final value = index < values.length ? values[index] : 0.0;
      final normalized = range > 0.0001 ? (value - minValue) / range : value;
      return (normalized.clamp(0.0, 1.0) * 255).round();
    });
  }
}
