import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:video_thumbnail/video_thumbnail.dart';

import '../models/privacy_scan_result.dart';

/// On-device OCR scan for emails and phone-like strings with bounding boxes.
class PrivacyScanService {
  PrivacyScanService._();
  static final PrivacyScanService instance = PrivacyScanService._();

  static final _emailRegex = RegExp(
    r"[a-zA-Z0-9](?:[a-zA-Z0-9._%+\-]*[a-zA-Z0-9])?@"
    r"[a-zA-Z0-9](?:[a-zA-Z0-9\-]*[a-zA-Z0-9])?"
    r"(?:\.[a-zA-Z]{2,})+",
  );

  /// Prefers numbers with separators or leading +, and enough digits.
  static final _phoneRegex = RegExp(
    r'(?<![\w])(?:\+|00)?[\s.\-]?\(?\d{1,4}\)?[\s.\-]?\d{2,4}[\s.\-]?\d{2,4}(?:[\s.\-]?\d{1,4})?(?![\w])',
  );

  Future<PrivacyScanResult> scanVideo(AssetEntity video) async {
    final file = await video.file;
    if (file == null) {
      return const PrivacyScanResult(score: 100, findings: []);
    }

    final durationMs = video.duration * 1000;
    // Slightly denser sampling for better detection coverage.
    final sampleFractions = [0.04, 0.18, 0.34, 0.5, 0.66, 0.82, 0.96];
    final findings = <PrivacyFinding>[];
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      for (final fraction in sampleFractions) {
        final timeMs = durationMs > 0
            ? (durationMs * fraction).round().clamp(0, durationMs - 1)
            : 0;
        final thumbPath = await VideoThumbnail.thumbnailFile(
          video: file.path,
          imageFormat: ImageFormat.PNG,
          timeMs: timeMs,
          quality: 85,
        );
        if (thumbPath == null) continue;

        final imageSize = await _imageSize(File(thumbPath));
        final recognized = await recognizer.processImage(
          InputImage.fromFilePath(thumbPath),
        );
        _collectMatchesFromBlocks(
          recognized,
          fraction: fraction,
          imageWidth: imageSize?.width ?? 0,
          imageHeight: imageSize?.height ?? 0,
          findings: findings,
        );
      }
    } finally {
      await recognizer.close();
    }

    final deduped = _dedupeFindings(findings);
    final penalty = deduped.length * 12;
    final score = (100 - penalty).clamp(0, 100);

    return PrivacyScanResult(score: score, findings: deduped);
  }

  Future<Size?> _imageSize(File file) async {
    try {
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final size = Size(image.width.toDouble(), image.height.toDouble());
      image.dispose();
      return size;
    } catch (_) {
      return null;
    }
  }

  void _collectMatchesFromBlocks(
    RecognizedText recognized, {
    required double fraction,
    required double imageWidth,
    required double imageHeight,
    required List<PrivacyFinding> findings,
  }) {
    final hasGeometry = imageWidth > 0 && imageHeight > 0;

    for (final block in recognized.blocks) {
      for (final line in block.lines) {
        _extractFromText(
          line.text,
          fraction: fraction,
          box: hasGeometry ? line.boundingBox : null,
          imageWidth: imageWidth,
          imageHeight: imageHeight,
          findings: findings,
        );
        for (final element in line.elements) {
          _extractFromText(
            element.text,
            fraction: fraction,
            box: hasGeometry ? element.boundingBox : null,
            imageWidth: imageWidth,
            imageHeight: imageHeight,
            findings: findings,
          );
        }
      }
    }

    // Fallback whole-frame text if structure yielded nothing for this sample.
    if (findings.where((f) => (f.timeFraction - fraction).abs() < 0.001).isEmpty) {
      _extractFromText(
        recognized.text,
        fraction: fraction,
        box: null,
        imageWidth: imageWidth,
        imageHeight: imageHeight,
        findings: findings,
      );
    }
  }

  void _extractFromText(
    String text, {
    required double fraction,
    required Rect? box,
    required double imageWidth,
    required double imageHeight,
    required List<PrivacyFinding> findings,
  }) {
    for (final match in _emailRegex.allMatches(text)) {
      final value = match.group(0)!;
      if (!_looksLikeEmail(value)) continue;
      findings.add(
        _finding(
          type: PrivacyFindingType.email,
          label: value,
          fraction: fraction,
          box: box,
          imageWidth: imageWidth,
          imageHeight: imageHeight,
        ),
      );
    }

    for (final match in _phoneRegex.allMatches(text)) {
      final value = match.group(0)!.trim();
      if (!_looksLikePhone(value)) continue;
      findings.add(
        _finding(
          type: PrivacyFindingType.phone,
          label: value,
          fraction: fraction,
          box: box,
          imageWidth: imageWidth,
          imageHeight: imageHeight,
        ),
      );
    }
  }

  PrivacyFinding _finding({
    required PrivacyFindingType type,
    required String label,
    required double fraction,
    required Rect? box,
    required double imageWidth,
    required double imageHeight,
  }) {
    double? left;
    double? top;
    double? width;
    double? height;
    if (box != null && imageWidth > 0 && imageHeight > 0) {
      // Pad slightly so covers fully hide glyphs.
      const pad = 0.012;
      left = ((box.left / imageWidth) - pad).clamp(0.0, 1.0);
      top = ((box.top / imageHeight) - pad).clamp(0.0, 1.0);
      width = ((box.width / imageWidth) + pad * 2)
          .clamp(0.04, 1.0 - left);
      height = ((box.height / imageHeight) + pad * 2)
          .clamp(0.03, 1.0 - top);
    }
    return PrivacyFinding(
      type: type,
      label: label,
      timeFraction: fraction,
      left: left,
      top: top,
      width: width,
      height: height,
    );
  }

  bool _looksLikeEmail(String value) {
    if (value.length < 6 || value.length > 254) return false;
    if (value.contains('..')) return false;
    final at = value.indexOf('@');
    if (at <= 0 || at == value.length - 1) return false;
    final domain = value.substring(at + 1);
    return domain.contains('.') && !domain.startsWith('.') && !domain.endsWith('.');
  }

  bool _looksLikePhone(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10 || digits.length > 15) return false;
    // Reject obvious years / short codes / repeated digits.
    if (RegExp(r'^(\d)\1+$').hasMatch(digits)) return false;
    if (digits.startsWith('000')) return false;
    return true;
  }

  List<PrivacyFinding> _dedupeFindings(List<PrivacyFinding> input) {
    final seen = <String>{};
    final result = <PrivacyFinding>[];
    for (final finding in input) {
      final key = '${finding.type.name}:${finding.label.toLowerCase()}';
      if (!seen.add(key)) {
        // Prefer the entry that has a bounding box.
        final index = result.indexWhere(
          (f) =>
              f.type == finding.type &&
              f.label.toLowerCase() == finding.label.toLowerCase(),
        );
        if (index >= 0 && !result[index].hasBox && finding.hasBox) {
          result[index] = finding;
        }
        continue;
      }
      result.add(finding);
    }
    return result;
  }
}
