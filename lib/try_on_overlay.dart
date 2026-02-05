import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_mlkit_selfie_segmentation/google_mlkit_selfie_segmentation.dart';
import 'package:image_gallery_saver/image_gallery_saver.dart';

class TryOnOverlay extends StatefulWidget {
  final String backgroundPath;
  final String clothingPath;
  final bool editingEnabled;
  final ValueChanged<bool>? onEditingChanged;

  const TryOnOverlay({
    super.key,
    required this.backgroundPath,
    required this.clothingPath,
    required this.editingEnabled,
    this.onEditingChanged,
  });

  @override
  State<TryOnOverlay> createState() => _TryOnOverlayState();
}

class _TryOnOverlayState extends State<TryOnOverlay> {
  Offset _offset = const Offset(80, 160);
  double _scale = 1.0;
  Offset _startFocalPoint = Offset.zero;
  Offset _startOffset = Offset.zero;
  double _startScale = 1.0;
  static const double _minScale = 0.4;
  static const double _maxScale = 3.0;
  final SelfieSegmenter _segmenter = SelfieSegmenter(
    mode: SegmenterMode.single,
    enableRawSizeMask: false,
  );
  Uint8List? _segmentedBytes;
  bool _processing = false;
  bool _noPersonDetected = false;
  final GlobalKey _captureKey = GlobalKey();

  Widget _buildImage(String path, {required BoxFit fit}) {
    if (kIsWeb) {
      return Image.network(
        path,
        fit: fit,
        errorBuilder: (context, error, stackTrace) =>
            const Center(child: Icon(Icons.broken_image)),
      );
    }
    return Image.file(
      File(path),
      fit: fit,
      errorBuilder: (context, error, stackTrace) =>
          const Center(child: Icon(Icons.broken_image)),
    );
  }

  @override
  void initState() {
    super.initState();
    _segmentClothing();
  }

  @override
  void didUpdateWidget(covariant TryOnOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clothingPath != widget.clothingPath) {
      _segmentClothing();
    }
  }

  @override
  void dispose() {
    _segmenter.close();
    super.dispose();
  }

  Future<void> _segmentClothing() async {
    if (kIsWeb) return;
    final file = File(widget.clothingPath);
    if (!file.existsSync()) return;
    setState(() {
      _processing = true;
      _segmentedBytes = null;
      _noPersonDetected = false;
    });
    try {
      final inputImage = InputImage.fromFilePath(widget.clothingPath);
      final mask = await _segmenter.processImage(inputImage);
      if (mask == null) {
        throw StateError('Segmentation mask unavailable.');
      }
      final total = mask.width * mask.height;
      if (total == 0) {
        throw StateError('Segmentation mask is empty.');
      }
      var sum = 0.0;
      for (final c in mask.confidences) {
        sum += c;
      }
      final avg = sum / total;
      if (avg < 0.15) {
        if (!mounted) return;
        setState(() {
          _noPersonDetected = true;
        });
        return;
      }
      final imageBytes = await file.readAsBytes();
      final clothingImage = await _decodeUiImage(imageBytes);
      final maskImage = await _maskToImage(mask);
      final resultImage = await _applyMask(clothingImage, maskImage);
      final byteData = await resultImage.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (byteData == null) {
        throw StateError('Failed to encode segmented image.');
      }
      if (!mounted) return;
      setState(() {
        _segmentedBytes = byteData.buffer.asUint8List();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _segmentedBytes = null;
      });
    } finally {
      if (!mounted) return;
      setState(() {
        _processing = false;
      });
    }
  }

  Future<ui.Image> _decodeUiImage(Uint8List bytes) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromList(bytes, completer.complete);
    return completer.future;
  }

  Future<ui.Image> _maskToImage(SegmentationMask mask) async {
    final w = mask.width;
    final h = mask.height;
    if (mask.confidences.length < w * h) {
      throw StateError('Segmentation mask size mismatch.');
    }
    final rgba = Uint8List(w * h * 4);
    for (var i = 0; i < w * h; i++) {
      final confidence = mask.confidences[i].clamp(0.0, 1.0);
      final v = (confidence * 255).round();
      final base = i * 4;
      rgba[base] = 255;
      rgba[base + 1] = 255;
      rgba[base + 2] = 255;
      rgba[base + 3] = v;
    }
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      w,
      h,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  Future<ui.Image> _applyMask(ui.Image image, ui.Image mask) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint();
    canvas.drawImage(image, Offset.zero, paint);
    final maskPaint = Paint()..blendMode = BlendMode.dstIn;
    canvas.drawImageRect(
      mask,
      Rect.fromLTWH(0, 0, mask.width.toDouble(), mask.height.toDouble()),
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      maskPaint,
    );
    final picture = recorder.endRecording();
    return picture.toImage(image.width, image.height);
  }

  Future<void> _saveComposite() async {
    if (kIsWeb) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Web 版本暫不支援下載')),
      );
      return;
    }
    final boundary =
        _captureKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return;
    final result = await ImageGallerySaver.saveImage(
      data.buffer.asUint8List(),
      name: 'try_on_${DateTime.now().millisecondsSinceEpoch}',
    );
    if (!mounted) return;
    final ok = result is Map &&
        (result['isSuccess'] == true || result['success'] == true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? '已儲存到相簿' : '儲存失敗')),
    );
  }

  Offset _clampOffset(
    Offset raw,
    BoxConstraints constraints,
    double scale,
  ) {
    final baseX = constraints.maxWidth * 0.25;
    final baseY = constraints.maxHeight * 0.25;
    final scaleX = constraints.maxWidth * (scale - 1) / 2;
    final scaleY = constraints.maxHeight * (scale - 1) / 2;
    final clampX = (baseX + scaleX).clamp(24.0, constraints.maxWidth * 0.6);
    final clampY = (baseY + scaleY).clamp(24.0, constraints.maxHeight * 0.6);
    return Offset(
      raw.dx.clamp(-clampX, clampX),
      raw.dy.clamp(-clampY, clampY),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                key: _captureKey,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _buildImage(widget.backgroundPath, fit: BoxFit.contain),
                    IgnorePointer(
                      ignoring: !widget.editingEnabled,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onScaleStart: (details) {
                          _startFocalPoint = details.focalPoint;
                          _startOffset = _offset;
                          _startScale = _scale;
                        },
                        onScaleUpdate: (details) {
                          setState(() {
                            _scale = (_startScale * details.scale)
                                .clamp(_minScale, _maxScale);
                            final rawOffset = _startOffset +
                                (details.focalPoint - _startFocalPoint);
                            _offset = _clampOffset(
                              rawOffset,
                              constraints,
                              _scale,
                            );
                          });
                        },
                        child: Transform.translate(
                          offset: _offset,
                          child: Transform.scale(
                            scale: _scale,
                            child: _segmentedBytes != null
                                ? Image.memory(
                                    _segmentedBytes!,
                                    fit: BoxFit.contain,
                                  )
                                : _buildImage(
                                    widget.clothingPath,
                                    fit: BoxFit.contain,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0x33FFFFFF)),
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
              if (_noPersonDetected && !kIsWeb)
                const Positioned(
                  left: 12,
                  top: 12,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(0xAA000000),
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Text(
                        '未偵測到人像，已顯示原圖',
                        style: TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  ),
                ),
              if (_processing)
                const Positioned(
                  right: 12,
                  top: 12,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(0xAA000000),
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Text(
                        '人像切割中...',
                        style: TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xAA000000),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(
                          widget.editingEnabled ? Icons.lock_open : Icons.lock,
                          color: Colors.white,
                        ),
                        onPressed: () {
                          widget.onEditingChanged
                              ?.call(!widget.editingEnabled);
                        },
                      ),
                      const Icon(Icons.zoom_out, color: Colors.white, size: 18),
                      Expanded(
                        child: Slider(
                          value: _scale.clamp(_minScale, _maxScale),
                          min: _minScale,
                          max: _maxScale,
                          onChanged: widget.editingEnabled
                              ? (v) => setState(() => _scale = v)
                              : null,
                        ),
                      ),
                      const Icon(Icons.zoom_in, color: Colors.white, size: 18),
                      IconButton(
                        icon: const Icon(Icons.refresh, color: Colors.white),
                        onPressed: widget.editingEnabled
                            ? () {
                          setState(() {
                            _scale = 1.0;
                            _offset = const Offset(80, 160);
                          });
                        }
                            : null,
                      ),
                      IconButton(
                        icon: const Icon(Icons.download, color: Colors.white),
                        onPressed: widget.editingEnabled ? null : _saveComposite,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
