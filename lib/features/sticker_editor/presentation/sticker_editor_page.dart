import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;

import '../../../core/image/brush_mask_processor.dart';
import '../../../core/image/sticker_processor.dart';
import '../../sticker_review/presentation/sticker_draft.dart';
import '../../stickers/providers/sticker_providers.dart';

enum _EditorMode { polygon, brush }

class StickerEditorPage extends ConsumerStatefulWidget {
  const StickerEditorPage({super.key, required this.draft});

  final StickerDraft draft;

  @override
  ConsumerState<StickerEditorPage> createState() => _StickerEditorPageState();
}

class _StickerEditorPageState extends ConsumerState<StickerEditorPage> {
  var _mode = _EditorMode.polygon;
  var _style = const StickerStyle();
  var _brushRestore = false;
  var _brushSize = 0.025;
  var _isSaving = false;
  var _addPointMode = false;
  int? _selectedPoint;
  Size? _imageSize;
  late List<StickerPoint> _points;
  final List<BrushStroke> _strokes = [];
  List<StickerPoint> _activeStroke = [];

  @override
  void initState() {
    super.initState();
    _points = List.of(widget.draft.polygonPoints ?? _defaultPoints);
    _loadImageSize();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFAF5),
      appBar: AppBar(
        title: const Text('Edit Cutout'),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x16000000),
                        blurRadius: 26,
                        offset: Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final size = Size(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                        final imageSize = _imageSize;
                        if (imageSize == null) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final imageRect = _containedRect(size, imageSize);
                        return GestureDetector(
                          onTapDown: (details) =>
                              _tap(details.localPosition, imageRect),
                          onPanStart: (details) =>
                              _panStart(details.localPosition, imageRect),
                          onPanUpdate: (details) =>
                              _panUpdate(details.localPosition, imageRect),
                          onPanEnd: (_) => _panEnd(),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Positioned.fromRect(
                                rect: imageRect,
                                child: Image.file(
                                  File(widget.draft.originalImagePath),
                                  fit: BoxFit.fill,
                                ),
                              ),
                              CustomPaint(
                                painter: _EditorPainter(
                                  imageRect: imageRect,
                                  mode: _mode,
                                  points: _points,
                                  selectedPoint: _selectedPoint,
                                  strokes: _strokes,
                                  activeStroke: _activeStroke,
                                  brushSize: _brushSize,
                                  brushRestore: _brushRestore,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            _Controls(
              mode: _mode,
              style: _style,
              addPointMode: _addPointMode,
              brushRestore: _brushRestore,
              brushSize: _brushSize,
              isSaving: _isSaving,
              onModeChanged: (mode) => setState(() => _mode = mode),
              onAddPoint: () => setState(() => _addPointMode = !_addPointMode),
              onDeletePoint: _deleteSelectedPoint,
              onReset: () => setState(() {
                _points = List.of(_defaultPoints);
                _selectedPoint = null;
                _strokes.clear();
              }),
              onPreview: _save,
              onStyleChanged: (style) => setState(() => _style = style),
              onBrushRestoreChanged: (value) =>
                  setState(() => _brushRestore = value),
              onBrushSizeChanged: (value) => setState(() => _brushSize = value),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadImageSize() async {
    final decoded = img.decodeImage(
      await File(widget.draft.originalImagePath).readAsBytes(),
    );
    if (!mounted || decoded == null) return;
    setState(
      () => _imageSize = Size(
        decoded.width.toDouble(),
        decoded.height.toDouble(),
      ),
    );
  }

  Rect _containedRect(Size containerSize, Size imageSize) {
    final scale = math.min(
      containerSize.width / imageSize.width,
      containerSize.height / imageSize.height,
    );
    final width = imageSize.width * scale;
    final height = imageSize.height * scale;
    return Rect.fromLTWH(
      (containerSize.width - width) / 2,
      (containerSize.height - height) / 2,
      width,
      height,
    );
  }

  void _tap(Offset position, Rect imageRect) {
    final normalized = _normalize(position, imageRect);
    if (_mode != _EditorMode.polygon) return;
    setState(() {
      if (_addPointMode) {
        final index = _nearestEdge(normalized);
        _points.insert(index + 1, normalized);
        _selectedPoint = index + 1;
        _addPointMode = false;
      } else {
        _selectedPoint = _nearestPoint(normalized);
      }
    });
  }

  void _panStart(Offset position, Rect imageRect) {
    final normalized = _normalize(position, imageRect);
    if (_mode == _EditorMode.brush) {
      setState(() => _activeStroke = [normalized]);
      return;
    }
    setState(() => _selectedPoint = _nearestPoint(normalized));
  }

  void _panUpdate(Offset position, Rect imageRect) {
    final normalized = _normalize(position, imageRect);
    if (_mode == _EditorMode.brush) {
      setState(() => _activeStroke = [..._activeStroke, normalized]);
      return;
    }
    final index = _selectedPoint;
    if (index == null) return;
    setState(() => _points[index] = normalized);
  }

  void _panEnd() {
    if (_mode != _EditorMode.brush || _activeStroke.isEmpty) return;
    setState(() {
      _strokes.add(
        BrushStroke(
          points: _activeStroke,
          radiusNormalized: _brushSize,
          restore: _brushRestore,
        ),
      );
      _activeStroke = [];
    });
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      final result = _mode == _EditorMode.brush && _strokes.isNotEmpty
          ? await ref
                .read(brushMaskProcessorProvider)
                .process(
                  id: widget.draft.id,
                  originalImagePath: widget.draft.originalImagePath,
                  maskImagePath: widget.draft.maskImagePath,
                  strokes: _strokes,
                  style: _style,
                )
          : await ref
                .read(polygonMaskProcessorProvider)
                .process(
                  id: widget.draft.id,
                  originalImagePath: widget.draft.originalImagePath,
                  polygonPoints: _points,
                  style: _style,
                );
      final updated = widget.draft.copyWith(
        stickerImagePath: result.stickerImagePath,
        thumbnailPath: result.thumbnailPath,
        maskImagePath: result.maskImagePath,
        polygonPoints: result.polygonPoints ?? _points,
        usedAutoCutout: result.usedAutoCutout,
        processingNote: result.processingNote,
        updatedAt: DateTime.now(),
      );
      if (!mounted) return;
      context.go('/review', extra: updated);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not save cutout')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _deleteSelectedPoint() {
    final index = _selectedPoint;
    if (index == null || _points.length <= 3) return;
    setState(() {
      _points.removeAt(index);
      _selectedPoint = null;
    });
  }

  StickerPoint _normalize(Offset position, Rect imageRect) {
    return StickerPoint(
      xNormalized: ((position.dx - imageRect.left) / imageRect.width).clamp(
        0,
        1,
      ),
      yNormalized: ((position.dy - imageRect.top) / imageRect.height).clamp(
        0,
        1,
      ),
    );
  }

  int _nearestPoint(StickerPoint point) {
    var best = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < _points.length; i++) {
      final distance = _distance(point, _points[i]);
      if (distance < bestDistance) {
        best = i;
        bestDistance = distance;
      }
    }
    return best;
  }

  int _nearestEdge(StickerPoint point) {
    var best = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < _points.length; i++) {
      final next = (i + 1) % _points.length;
      final distance = _distanceToSegment(point, _points[i], _points[next]);
      if (distance < bestDistance) {
        best = i;
        bestDistance = distance;
      }
    }
    return best;
  }

  double _distance(StickerPoint a, StickerPoint b) {
    final dx = a.xNormalized - b.xNormalized;
    final dy = a.yNormalized - b.yNormalized;
    return math.sqrt(dx * dx + dy * dy);
  }

  double _distanceToSegment(StickerPoint p, StickerPoint a, StickerPoint b) {
    final dx = b.xNormalized - a.xNormalized;
    final dy = b.yNormalized - a.yNormalized;
    final lengthSquared = dx * dx + dy * dy;
    if (lengthSquared == 0) return _distance(p, a);
    final t =
        (((p.xNormalized - a.xNormalized) * dx +
                    (p.yNormalized - a.yNormalized) * dy) /
                lengthSquared)
            .clamp(0.0, 1.0);
    final projection = StickerPoint(
      xNormalized: a.xNormalized + t * dx,
      yNormalized: a.yNormalized + t * dy,
    );
    return _distance(p, projection);
  }
}

class _EditorPainter extends CustomPainter {
  const _EditorPainter({
    required this.imageRect,
    required this.mode,
    required this.points,
    required this.selectedPoint,
    required this.strokes,
    required this.activeStroke,
    required this.brushSize,
    required this.brushRestore,
  });

  final Rect imageRect;
  final _EditorMode mode;
  final List<StickerPoint> points;
  final int? selectedPoint;
  final List<BrushStroke> strokes;
  final List<StickerPoint> activeStroke;
  final double brushSize;
  final bool brushRestore;

  @override
  void paint(Canvas canvas, Size size) {
    if (mode == _EditorMode.polygon) {
      final path = Path();
      for (var i = 0; i < points.length; i++) {
        final offset = _offset(points[i]);
        if (i == 0) {
          path.moveTo(offset.dx, offset.dy);
        } else {
          path.lineTo(offset.dx, offset.dy);
        }
      }
      path.close();
      canvas.drawPath(path, Paint()..color = const Color(0x33D85D49));
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFD85D49)
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke,
      );
      for (var i = 0; i < points.length; i++) {
        canvas.drawCircle(
          _offset(points[i]),
          selectedPoint == i ? 11 : 8,
          Paint()..color = selectedPoint == i ? Colors.black : Colors.white,
        );
        canvas.drawCircle(
          _offset(points[i]),
          selectedPoint == i ? 7 : 5,
          Paint()..color = const Color(0xFFD85D49),
        );
      }
    } else {
      final overlay = Paint()
        ..color = const Color(0x44D85D49)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final stroke in [
        ...strokes,
        if (activeStroke.isNotEmpty)
          BrushStroke(
            points: activeStroke,
            radiusNormalized: brushSize,
            restore: brushRestore,
          ),
      ]) {
        overlay
          ..color = stroke.restore
              ? const Color(0x553EA56A)
              : const Color(0x66D85D49)
          ..strokeWidth =
              stroke.radiusNormalized * math.max(size.width, size.height) * 2;
        for (var i = 1; i < stroke.points.length; i++) {
          canvas.drawLine(
            _offset(stroke.points[i - 1]),
            _offset(stroke.points[i]),
            overlay,
          );
        }
      }
    }
  }

  Offset _offset(StickerPoint point) {
    return Offset(
      imageRect.left + point.xNormalized * imageRect.width,
      imageRect.top + point.yNormalized * imageRect.height,
    );
  }

  @override
  bool shouldRepaint(covariant _EditorPainter oldDelegate) => true;
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.mode,
    required this.style,
    required this.addPointMode,
    required this.brushRestore,
    required this.brushSize,
    required this.isSaving,
    required this.onModeChanged,
    required this.onAddPoint,
    required this.onDeletePoint,
    required this.onReset,
    required this.onPreview,
    required this.onStyleChanged,
    required this.onBrushRestoreChanged,
    required this.onBrushSizeChanged,
  });

  final _EditorMode mode;
  final StickerStyle style;
  final bool addPointMode;
  final bool brushRestore;
  final double brushSize;
  final bool isSaving;
  final ValueChanged<_EditorMode> onModeChanged;
  final VoidCallback onAddPoint;
  final VoidCallback onDeletePoint;
  final VoidCallback onReset;
  final VoidCallback onPreview;
  final ValueChanged<StickerStyle> onStyleChanged;
  final ValueChanged<bool> onBrushRestoreChanged;
  final ValueChanged<double> onBrushSizeChanged;

  @override
  Widget build(BuildContext context) {
    const colors = [0xFFFFFFFF, 0xFFFFF2DD, 0xFF191512, 0xFF9E7040, 0xFFD85D49];

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<_EditorMode>(
              segments: const [
                ButtonSegment(
                  value: _EditorMode.polygon,
                  label: Text('Polygon'),
                ),
                ButtonSegment(value: _EditorMode.brush, label: Text('Brush')),
              ],
              selected: {mode},
              onSelectionChanged: (value) => onModeChanged(value.first),
            ),
            const SizedBox(height: 12),
            if (mode == _EditorMode.polygon)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: onAddPoint,
                    icon: const Icon(Icons.add),
                    label: Text(addPointMode ? 'Tap edge' : 'Add point'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onDeletePoint,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete point'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onReset,
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Reset outline'),
                  ),
                ],
              )
            else
              Column(
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Erase')),
                      ButtonSegment(value: true, label: Text('Restore')),
                    ],
                    selected: {brushRestore},
                    onSelectionChanged: (value) =>
                        onBrushRestoreChanged(value.first),
                  ),
                  Slider(
                    value: brushSize,
                    min: 0.008,
                    max: 0.08,
                    onChanged: onBrushSizeChanged,
                  ),
                ],
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('Border'),
                Switch(
                  value: style.borderEnabled,
                  onChanged: (value) =>
                      onStyleChanged(style.copyWith(borderEnabled: value)),
                ),
                Expanded(
                  child: Slider(
                    value: style.borderWidth.clamp(0, 30),
                    min: 0,
                    max: 30,
                    onChanged: (value) =>
                        onStyleChanged(style.copyWith(borderWidth: value)),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                for (final color in colors)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => onStyleChanged(
                        style.copyWith(borderColorArgb: color),
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(color),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: style.borderColorArgb == color
                                ? const Color(0xFFD85D49)
                                : const Color(0xFFE1DAD4),
                            width: style.borderColorArgb == color ? 3 : 1,
                          ),
                        ),
                        child: const SizedBox(width: 34, height: 34),
                      ),
                    ),
                  ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: isSaving ? null : onPreview,
                  icon: isSaving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.visibility_outlined),
                  label: const Text('Preview cutout'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

const _defaultPoints = [
  StickerPoint(xNormalized: 0.2, yNormalized: 0.12),
  StickerPoint(xNormalized: 0.8, yNormalized: 0.12),
  StickerPoint(xNormalized: 0.9, yNormalized: 0.5),
  StickerPoint(xNormalized: 0.78, yNormalized: 0.9),
  StickerPoint(xNormalized: 0.22, yNormalized: 0.9),
  StickerPoint(xNormalized: 0.1, yNormalized: 0.5),
];
