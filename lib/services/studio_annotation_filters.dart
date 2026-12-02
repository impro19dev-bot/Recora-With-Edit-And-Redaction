import 'package:flutter/material.dart' show Color;

import '../models/studio_annotation.dart';
import 'studio_annotation_geometry.dart';

/// Builds FFmpeg filter_complex for PNG annotation overlays.
abstract final class StudioAnnotationFilters {
  /// Chains full-frame transparent PNG overlays with timed enable expressions.
  /// Inputs: 0 = video, 1..N = PNG stills (looped).
  static String overlayFilterComplex({
    required int overlayCount,
    required List<StudioAnnotation> annotations,
  }) {
    if (overlayCount == 0 || annotations.isEmpty) {
      return '[0:v]format=yuv420p[outv]';
    }
    if (overlayCount != annotations.length) {
      throw ArgumentError('overlayCount must match annotations.length');
    }

    final buffer = StringBuffer();
    var current = '[0:v]';
    for (var i = 0; i < annotations.length; i++) {
      final a = annotations[i];
      final enable = StudioAnnotationGeometry.enableExpression(a.start, a.end);
      final overlayIn = '[${i + 1}:v]';
      final out = i == annotations.length - 1 ? '[outv]' : '[v$i]';
      buffer.write(
        '$current$overlayIn overlay=0:0:format=auto:enable=\'$enable\'$out;',
      );
      current = out;
    }
    return buffer.toString();
  }

  /// Optional drawtext fragment (probe path). Geometry mirrors PNG renderer.
  static String drawTextFilter({
    required StudioAnnotation annotation,
    required int videoWidth,
    required int videoHeight,
    required String fontFile,
  }) {
    final rect = StudioAnnotationGeometry.normalizedRect(annotation);
    final x = (rect.left * videoWidth).round();
    final y = (rect.top * videoHeight).round();
    final fontSize =
        StudioAnnotationGeometry.fontSizePx(annotation, videoHeight.toDouble())
            .round();
    final enable =
        StudioAnnotationGeometry.enableExpression(annotation.start, annotation.end);
    final text = annotation.text
        .replaceAll('\\', r'\\')
        .replaceAll(':', r'\:')
        .replaceAll("'", r"\'");
    final color = ffmpegColor(annotation.color);
    return 'drawtext=fontfile=$fontFile:text=\'$text\':fontsize=$fontSize:'
        'fontcolor=$color:x=$x:y=$y:enable=\'$enable\'';
  }

  static String ffmpegColor(Color c) {
    final a = (c.a * 255.0).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    final r = (c.r * 255.0).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    final g = (c.g * 255.0).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    final b = (c.b * 255.0).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    return '0x$r$g$b$a';
  }
}
