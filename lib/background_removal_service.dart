import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_selfie_segmentation/google_mlkit_selfie_segmentation.dart';
import 'package:path_provider/path_provider.dart';

class BackgroundRemovalService {
  final SelfieSegmenter _segmenter = SelfieSegmenter(
    mode: SegmenterMode.single,
    enableRawSizeMask: false,
  );

  Future<Uint8List?> removeBackgroundBytes(String imagePath) async {
    if (kIsWeb) return null;
    final file = File(imagePath);
    if (!file.existsSync()) return null;
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final mask = await _segmenter.processImage(inputImage);
      if (mask == null) return null;
      final total = mask.width * mask.height;
      if (total == 0) return null;
      var sum = 0.0;
      for (final c in mask.confidences) {
        sum += c;
      }
      final avg = sum / total;
      if (avg < 0.15) return null;
      final imageBytes = await file.readAsBytes();
      final clothingImage = await _decodeUiImage(imageBytes);
      final maskImage = await _maskToImage(mask);
      final resultImage = await _applyMask(clothingImage, maskImage);
      final byteData = await resultImage.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (byteData == null) return null;
      return byteData.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  Future<String?> removeBackgroundToFile(String imagePath) async {
    final bytes = await removeBackgroundBytes(imagePath);
    if (bytes == null) return null;
    final dir = await getApplicationDocumentsDirectory();
    final imagesDir = Directory('${dir.path}/clothing_images');
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }
    final filename = 'bg_${DateTime.now().millisecondsSinceEpoch}.png';
    final outFile = File('${imagesDir.path}/$filename');
    await outFile.writeAsBytes(bytes, flush: true);
    return outFile.path;
  }

  Future<void> close() => _segmenter.close();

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
    final canvas = ui.Canvas(recorder);
    final paint = ui.Paint();
    canvas.drawImage(image, ui.Offset.zero, paint);
    final maskPaint = ui.Paint()..blendMode = ui.BlendMode.dstIn;
    canvas.drawImageRect(
      mask,
      ui.Rect.fromLTWH(0, 0, mask.width.toDouble(), mask.height.toDouble()),
      ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      maskPaint,
    );
    final picture = recorder.endRecording();
    return picture.toImage(image.width, image.height);
  }
}
