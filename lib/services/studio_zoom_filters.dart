import 'dart:math' as math;

import '../models/studio_zoom.dart';
import 'studio_zoom_math.dart';

/// Builds FFmpeg filter_complex for piecewise Guided Zoom (matches [StudioZoomMath]).
abstract final class StudioZoomFilters {
  static const int exportFps = 30;

  /// Piecewise trim → zoompan/scale → concat. Output label `[outv]`.
  static String filterComplex({
    required List<StudioZoomKeyframe> keyframes,
    required Duration clipDuration,
    required int width,
    required int height,
  }) {
    final keys = StudioZoomMath.normalizeKeyframes(
      keyframes,
      clipDuration: clipDuration,
    );
    if (keys.isEmpty) {
      return '[0:v]scale=${_even(width)}:${_even(height)}:flags=bicubic,'
          'setsar=1,fps=$exportFps,format=yuv420p[outv]';
    }

    final cuts = <Duration>{Duration.zero, clipDuration};
    for (final k in keys) {
      cuts.add(k.time);
    }
    final times = cuts.toList()..sort();

    // Collapse duplicate / zero-length spans.
    final spans = <({Duration start, Duration end})>[];
    for (var i = 0; i < times.length - 1; i++) {
      if (times[i + 1] > times[i]) {
        spans.add((start: times[i], end: times[i + 1]));
      }
    }
    if (spans.isEmpty) {
      return '[0:v]scale=${_even(width)}:${_even(height)}:flags=bicubic,'
          'setsar=1,fps=$exportFps,format=yuv420p[outv]';
    }

    final buffer = StringBuffer();
    final labels = <String>[];
    final outW = _even(width);
    final outH = _even(height);

    for (var i = 0; i < spans.length; i++) {
      final span = spans[i];
      final startSec = span.start.inMilliseconds / 1000.0;
      final endSec = span.end.inMilliseconds / 1000.0;
      final durSec = math.max(endSec - startSec, 1 / exportFps);
      final frames = math.max(1, (durSec * exportFps).round());

      final a = StudioZoomMath.sampleAt(keys, span.start);
      final b = StudioZoomMath.sampleAt(keys, span.end);
      // Use ease from the keyframe that begins this span when available.
      final ease = _easeForSpan(keys, span.start);

      final label = spans.length == 1 ? '[outv]' : '[vz$i]';
      if (spans.length > 1) labels.add(label);

      final isStatic = (a.scale - b.scale).abs() < 0.001 &&
          (a.centerX - b.centerX).abs() < 0.001 &&
          (a.centerY - b.centerY).abs() < 0.001;

      buffer.write(
        '[0:v]trim=start=${startSec.toStringAsFixed(3)}:'
        'end=${endSec.toStringAsFixed(3)},setpts=PTS-STARTPTS,',
      );

      if (isStatic && (a.scale - 1.0).abs() < 0.001) {
        buffer.write(
          'scale=$outW:$outH:flags=bicubic,setsar=1,fps=$exportFps,'
          'format=yuv420p$label;',
        );
        continue;
      }

      if (isStatic) {
        final crop = StudioZoomMath.cropRect(
          sample: a,
          width: width,
          height: height,
        );
        buffer.write(
          'crop=${crop.width.round()}:${crop.height.round()}:'
          '${crop.left.round()}:${crop.top.round()},'
          'scale=$outW:$outH:flags=bicubic,setsar=1,fps=$exportFps,'
          'format=yuv420p$label;',
        );
        continue;
      }

      // Animated zoompan; z/x/y expressions follow the same lerp+ease as preview.
      final zExpr = _lerpExpr(a.scale, b.scale, frames, ease);
      final cxExpr = _lerpExpr(a.centerX, b.centerX, frames, ease);
      final cyExpr = _lerpExpr(a.centerY, b.centerY, frames, ease);
      final xExpr = '($cxExpr)*iw-iw/zoom/2';
      final yExpr = '($cyExpr)*ih-ih/zoom/2';

      buffer.write(
        'zoompan=z=\'$zExpr\':x=\'$xExpr\':y=\'$yExpr\':'
        'd=$frames:s=${outW}x$outH:fps=$exportFps,'
        'format=yuv420p$label;',
      );
    }

    if (labels.isEmpty) {
      return buffer.toString();
    }

    buffer.write(labels.join());
    buffer.write('concat=n=${labels.length}:v=1:a=0[outv]');
    return buffer.toString();
  }

  static StudioZoomEase _easeForSpan(
    List<StudioZoomKeyframe> keys,
    Duration start,
  ) {
    for (final k in keys) {
      if (k.time == start) return k.ease;
    }
    // Nearest previous keyframe ease.
    StudioZoomEase ease = StudioZoomEase.easeInOut;
    for (final k in keys) {
      if (k.time <= start) ease = k.ease;
    }
    return ease;
  }

  /// Progress `on/(n-1)` with optional smoothstep, then lerp a→b.
  static String _lerpExpr(
    double a,
    double b,
    int frames,
    StudioZoomEase ease,
  ) {
    final n = math.max(frames, 2);
    final p = 'on/${n - 1}';
    final eased = switch (ease) {
      StudioZoomEase.linear => p,
      StudioZoomEase.easeInOut => '($p)*($p)*(3-2*($p))',
    };
    return '$a+($b-($a))*($eased)';
  }

  static int _even(int v) {
    final x = math.max(v, 2);
    return x - (x % 2);
  }
}
