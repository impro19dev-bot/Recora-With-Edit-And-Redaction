import 'dart:math' as math;
import 'dart:ui';

import '../models/studio_annotation.dart';

/// Pure geometry + timing helpers for Phase 3B-2 (unit-testable).
abstract final class StudioAnnotationGeometry {
  static const double minBox = 0.04;
  static const double minDurationMs = 200;

  static Rect normalizedRect(StudioAnnotation a) {
    return Rect.fromLTWH(
      a.left.clamp(0.0, 1.0),
      a.top.clamp(0.0, 1.0),
      a.width.clamp(minBox, 1.0),
      a.height.clamp(minBox, 1.0),
    );
  }

  static Rect pixelRect(StudioAnnotation a, Size videoSize) {
    final n = normalizedRect(a);
    return Rect.fromLTWH(
      n.left * videoSize.width,
      n.top * videoSize.height,
      n.width * videoSize.width,
      n.height * videoSize.height,
    );
  }

  static Offset pixelPoint(double nx, double ny, Size videoSize) {
    return Offset(nx * videoSize.width, ny * videoSize.height);
  }

  /// Clamp a moved/resized box so it stays inside the frame.
  static StudioAnnotation clampBox(
    StudioAnnotation a, {
    required double left,
    required double top,
    required double width,
    required double height,
  }) {
    var w = width.clamp(minBox, 1.0);
    var h = height.clamp(minBox, 1.0);
    var l = left.clamp(0.0, 1.0 - w);
    var t = top.clamp(0.0, 1.0 - h);
    return a.copyWith(left: l, top: t, width: w, height: h);
  }

  static StudioAnnotation clampArrow(
    StudioAnnotation a, {
    required double x1,
    required double y1,
    required double x2,
    required double y2,
  }) {
    return a.copyWith(
      left: x1.clamp(0.0, 1.0),
      top: y1.clamp(0.0, 1.0),
      x2: x2.clamp(0.0, 1.0),
      y2: y2.clamp(0.0, 1.0),
    );
  }

  static StudioAnnotation clampTiming(
    StudioAnnotation a, {
    required Duration start,
    required Duration end,
    required Duration clipDuration,
  }) {
    final maxMs = math.max(clipDuration.inMilliseconds, 0);
    var s = start.inMilliseconds.clamp(0, maxMs).toInt();
    var e = end.inMilliseconds.clamp(0, maxMs).toInt();
    if (e - s < minDurationMs) {
      e = (s + minDurationMs).clamp(0, maxMs).toInt();
      if (e - s < minDurationMs) {
        s = (e - minDurationMs).clamp(0, maxMs).toInt();
      }
    }
    return a.copyWith(
      start: Duration(milliseconds: s),
      end: Duration(milliseconds: e),
    );
  }

  /// FFmpeg enable expression for timed overlay (seconds).
  static String enableExpression(Duration start, Duration end) {
    final s = (start.inMilliseconds / 1000.0).toStringAsFixed(3);
    final e = (end.inMilliseconds / 1000.0).toStringAsFixed(3);
    return "between(t\\,$s\\,$e)";
  }

  static bool overlapsTime(StudioAnnotation a, Duration position) =>
      a.visibleAt(position);

  static TextAlign textAlign(StudioTextAlign align) => switch (align) {
        StudioTextAlign.left => TextAlign.left,
        StudioTextAlign.center => TextAlign.center,
        StudioTextAlign.right => TextAlign.right,
      };

  static double fontSizePx(StudioAnnotation a, double videoHeight) =>
      (a.fontSizeNorm * videoHeight).clamp(10.0, videoHeight * 0.25);

  static double strokePx(StudioAnnotation a, double videoHeight) =>
      (a.strokeWidthNorm * videoHeight).clamp(1.0, 24.0);

  static double outlinePx(StudioAnnotation a, double videoHeight) =>
      (a.outlineWidthNorm * videoHeight).clamp(0.0, 12.0);
}
