import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'models.dart';

class ScoredClothingItem {
  final ClothingItem item;
  final double score;

  const ScoredClothingItem(this.item, this.score);
}

/// Lightweight image similarity search using color histograms.
/// This is a local fallback that can be swapped with real AI embeddings.
class ImageSearchService {
  ImageSearchService({
    int binsPerChannel = 8,
    int maxSamples = 4000,
    int gridSize = 6,
  })  : _binsPerChannel = binsPerChannel,
        _maxSamples = maxSamples,
        _gridSize = gridSize,
        _binCount = binsPerChannel * binsPerChannel * binsPerChannel;

  final int _binsPerChannel;
  final int _binCount;
  final int _maxSamples;
  final int _gridSize;
  final Map<String, List<double>> _cache = {};

  void evict(String path) => _cache.remove(path);

  Future<List<ScoredClothingItem>> searchByImage(
    String queryPath,
    List<ClothingItem> items, {
    int limit = 12,
    double minScore = 0.7,
  }) async {
    final query = await _embeddingForPath(queryPath);
    if (query == null) return const [];

    final results = <ScoredClothingItem>[];
    for (final item in items) {
      if (item.imagePaths.isEmpty) continue;
      double bestScore = 0;
      for (final path in item.imagePaths) {
        final embedding = await _embeddingForPath(path);
        if (embedding == null) continue;
        final score = _cosineSimilarity(query, embedding);
        if (score > bestScore) bestScore = score;
      }
      if (bestScore >= minScore) {
        results.add(ScoredClothingItem(item, bestScore));
      }
    }

    results.sort((a, b) => b.score.compareTo(a.score));
    if (results.length > limit) {
      return results.sublist(0, limit);
    }
    return results;
  }

  Future<List<double>?> _embeddingForPath(String path) async {
    final cached = _cache[path];
    if (cached != null) return cached;

    final bytes = await _loadBytes(path);
    if (bytes == null || bytes.isEmpty) return null;

    try {
      final image = await _decodeImage(bytes);
      final byteData = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (byteData == null) return null;
      final rgba = byteData.buffer.asUint8List();
      final hist = _histogramEmbedding(rgba);
      final grid = _thumbnailEmbedding(rgba, image.width, image.height);
      final embedding = _normalizeVector([...hist, ...grid]);
      _cache[path] = embedding;
      return embedding;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> _loadBytes(String path) async {
    if (kIsWeb) {
      return null;
    }
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      return await file.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  List<double> _histogramEmbedding(Uint8List rgba) {
    final bins = List<double>.filled(_binCount, 0);
    final pixelCount = rgba.length ~/ 4;
    if (pixelCount == 0) return bins;

    final step = max(1, pixelCount ~/ _maxSamples);
    for (var i = 0; i < pixelCount; i += step) {
      final offset = i * 4;
      final r = rgba[offset];
      final g = rgba[offset + 1];
      final b = rgba[offset + 2];
      final rBin = (r * _binsPerChannel) >> 8;
      final gBin = (g * _binsPerChannel) >> 8;
      final bBin = (b * _binsPerChannel) >> 8;
      final idx = (rBin * _binsPerChannel + gBin) * _binsPerChannel + bBin;
      bins[idx] += 1;
    }

    var norm = 0.0;
    for (final v in bins) {
      norm += v * v;
    }
    norm = sqrt(norm);
    if (norm > 0) {
      for (var i = 0; i < bins.length; i++) {
        bins[i] /= norm;
      }
    }
    return bins;
  }

  List<double> _thumbnailEmbedding(
    Uint8List rgba,
    int width,
    int height,
  ) {
    final cells = _gridSize * _gridSize;
    final values = List<double>.filled(cells * 3, 0);
    final counts = List<int>.filled(cells, 0);
    final pixelCount = width * height;
    if (pixelCount == 0) return values;

    final step = max(1, pixelCount ~/ _maxSamples);
    for (var i = 0; i < pixelCount; i += step) {
      final offset = i * 4;
      final x = i % width;
      final y = i ~/ width;
      final cx = (x * _gridSize) ~/ width;
      final cy = (y * _gridSize) ~/ height;
      final cell = cy * _gridSize + cx;
      final base = cell * 3;
      values[base] += rgba[offset] / 255.0;
      values[base + 1] += rgba[offset + 1] / 255.0;
      values[base + 2] += rgba[offset + 2] / 255.0;
      counts[cell] += 1;
    }

    for (var cell = 0; cell < cells; cell++) {
      final count = counts[cell];
      if (count == 0) continue;
      final base = cell * 3;
      values[base] /= count;
      values[base + 1] /= count;
      values[base + 2] /= count;
    }

    return _normalizeVector(values);
  }

  List<double> _normalizeVector(List<double> values) {
    var norm = 0.0;
    for (final v in values) {
      norm += v * v;
    }
    norm = sqrt(norm);
    if (norm > 0) {
      for (var i = 0; i < values.length; i++) {
        values[i] /= norm;
      }
    }
    return values;
  }

  Future<ui.Image> _decodeImage(Uint8List bytes) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromList(bytes, (image) {
      completer.complete(image);
    });
    return completer.future;
  }

  double _cosineSimilarity(List<double> a, List<double> b) {
    final len = min(a.length, b.length);
    var sum = 0.0;
    for (var i = 0; i < len; i++) {
      sum += a[i] * b[i];
    }
    return sum;
  }
}
