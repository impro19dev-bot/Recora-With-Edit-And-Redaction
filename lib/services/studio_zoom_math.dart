import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart' show Matrix4;

import '../models/studio_zoom.dart';

/// Pure Guided Zoom math — preview and export must share this.
abstract final class StudioZoomMath {
  static const double minScale = 1.0;
  static const double maxScaleHard = 4.0;
  static const int minCropEdge = 2;
  static const int maxKeyframes = 24;
  static const int maxSegments = 12;

  static double clampScale(double scale, {required int width, required int height}) {
    final maxByRes = maxScaleForResolution(width, height);
    return scale.clamp(minScale, math.min(maxScaleHard, maxByRes));
  }

  /// Highest scale that keeps even crop edges ≥ [minCropEdge].
  static double maxScaleForResolution(int width, int height) {
    final w = math.max(width, minCropEdge);
    final h = math.max(height, minCropEdge);
    final byW = w / minCropEdge;
    final byH = h / minCropEdge;
    return math.min(maxScaleHard, math.min(byW, byH));
  }

  static double easeProgress(double t, StudioZoomEase ease) {
    final x = t.clamp(0.0, 1.0);
    return switch (ease) {
      StudioZoomEase.linear => x,
      StudioZoomEase.easeInOut => x * x * (3 - 2 * x), // smoothstep
    };
  }

  static double lerp(double a, double b, double t) => a + (b - a) * t;

  /// Expand a guided segment into keyframes (1x → peak → optional 1x).
  static List<StudioZoomKeyframe> keyframesFromSegment(
    StudioZoomSegment segment, {
    required Duration clipDuration,
  }) {
    final start = segment.start;
    var end = segment.end;
    if (end <= start) {
      end = start + const Duration(milliseconds: 800);
    }
    if (end > clipDuration) end = clipDuration;

    final span = end.inMilliseconds - start.inMilliseconds;
    final ramp = math.max(200, span ~/ 3);
    final midStart = Duration(milliseconds: start.inMilliseconds + ramp);
    final midEnd = Duration(
      milliseconds: math.max(
        midStart.inMilliseconds,
        end.inMilliseconds - (segment.returnToNormal ? ramp : 0),
      ),
    );

    final peak = segment.peakScale.clamp(minScale, maxScaleHard);
    final keys = <StudioZoomKeyframe>[
      StudioZoomKeyframe(
        time: start,
        scale: minScale,
        centerX: segment.centerX,
        centerY: segment.centerY,
        ease: segment.easeIn,
      ),
      StudioZoomKeyframe(
        time: midStart,
        scale: peak,
        centerX: segment.centerX,
        centerY: segment.centerY,
        ease: StudioZoomEase.linear,
      ),
    ];
    if (segment.returnToNormal) {
      keys.add(
        StudioZoomKeyframe(
          time: midEnd,
          scale: peak,
          centerX: segment.centerX,
          centerY: segment.centerY,
          ease: segment.easeOut,
        ),
      );
      keys.add(
        StudioZoomKeyframe(
          time: end,
          scale: minScale,
          centerX: segment.centerX,
          centerY: segment.centerY,
          ease: StudioZoomEase.linear,
        ),
      );
    } else {
      keys.add(
        StudioZoomKeyframe(
          time: end,
          scale: peak,
          centerX: segment.centerX,
          centerY: segment.centerY,
          ease: StudioZoomEase.linear,
        ),
      );
    }
    return keys;
  }

  static List<StudioZoomKeyframe> mergeSegmentKeyframes(
    List<StudioZoomSegment> segments, {
    required Duration clipDuration,
  }) {
    final all = <StudioZoomKeyframe>[];
    for (final s in segments) {
      all.addAll(keyframesFromSegment(s, clipDuration: clipDuration));
    }
    return normalizeKeyframes(all, clipDuration: clipDuration);
  }

  static List<StudioZoomKeyframe> normalizeKeyframes(
    List<StudioZoomKeyframe> input, {
    required Duration clipDuration,
  }) {
    if (input.isEmpty) return const [];
    final sorted = List<StudioZoomKeyframe>.from(input)
      ..sort((a, b) => a.time.compareTo(b.time));
    final maxMs = math.max(clipDuration.inMilliseconds, 0);
    return sorted
        .map(
          (k) => k.copyWith(
            time: Duration(
              milliseconds: k.time.inMilliseconds.clamp(0, maxMs).toInt(),
            ),
            scale: k.scale.clamp(minScale, maxScaleHard),
            centerX: k.centerX.clamp(0.0, 1.0),
            centerY: k.centerY.clamp(0.0, 1.0),
          ),
        )
        .toList();
  }

  /// Interpolated zoom at [time] from a sorted keyframe list.
  static StudioZoomSample sampleAt(
    List<StudioZoomKeyframe> keyframes,
    Duration time,
  ) {
    if (keyframes.isEmpty) {
      return const StudioZoomSample(scale: 1, centerX: 0.5, centerY: 0.5);
    }
    final sorted = normalizeKeyframes(
      keyframes,
      clipDuration: keyframes.last.time + const Duration(hours: 1),
    );
    final t = time.inMilliseconds;
    if (t <= sorted.first.time.inMilliseconds) {
      final k = sorted.first;
      return StudioZoomSample(
        scale: k.scale,
        centerX: k.centerX,
        centerY: k.centerY,
      );
    }
    if (t >= sorted.last.time.inMilliseconds) {
      final k = sorted.last;
      return StudioZoomSample(
        scale: k.scale,
        centerX: k.centerX,
        centerY: k.centerY,
      );
    }
    for (var i = 0; i < sorted.length - 1; i++) {
      final a = sorted[i];
      final b = sorted[i + 1];
      if (t >= a.time.inMilliseconds && t <= b.time.inMilliseconds) {
        final span = (b.time.inMilliseconds - a.time.inMilliseconds)
            .clamp(1, 1 << 30);
        final raw = (t - a.time.inMilliseconds) / span;
        final p = easeProgress(raw, a.ease);
        return StudioZoomSample(
          scale: lerp(a.scale, b.scale, p),
          centerX: lerp(a.centerX, b.centerX, p),
          centerY: lerp(a.centerY, b.centerY, p),
        );
      }
    }
    final k = sorted.last;
    return StudioZoomSample(
      scale: k.scale,
      centerX: k.centerX,
      centerY: k.centerY,
    );
  }

  /// Crop window in source pixels for a zoom sample (even dimensions).
  static Rect cropRect({
    required StudioZoomSample sample,
    required int width,
    required int height,
  }) {
    final scale = clampScale(sample.scale, width: width, height: height);
    var cropW = width / scale;
    var cropH = height / scale;
    // Even integers for H.264.
    var w = cropW.floor() & ~1;
    var h = cropH.floor() & ~1;
    w = math.max(w, minCropEdge);
    h = math.max(h, minCropEdge);
    if (w % 2 != 0) w -= 1;
    if (h % 2 != 0) h -= 1;

    var x = sample.centerX * width - w / 2;
    var y = sample.centerY * height - h / 2;
    x = x.clamp(0, (width - w).toDouble());
    y = y.clamp(0, (height - h).toDouble());
    var xi = x.round() & ~1;
    var yi = y.round() & ~1;
    xi = xi.clamp(0, width - w);
    yi = yi.clamp(0, height - h);
    return Rect.fromLTWH(xi.toDouble(), yi.toDouble(), w.toDouble(), h.toDouble());
  }

  /// Matrix for preview: scale around normalized center inside a fitted video.
  static Matrix4 previewMatrix({
    required StudioZoomSample sample,
    required Size renderSize,
  }) {
    final cx = sample.centerX * renderSize.width;
    final cy = sample.centerY * renderSize.height;
    final s = sample.scale.clamp(minScale, maxScaleHard);
    final m = Matrix4.identity();
    m.translateByDouble(cx, cy, 0, 1);
    m.scaleByDouble(s, s, 1, 1);
    m.translateByDouble(-cx, -cy, 0, 1);
    return m;
  }
}
