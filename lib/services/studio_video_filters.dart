import 'dart:math' as math;

import '../models/studio_export_options.dart';

/// Pure FFmpeg filter / geometry helpers for Studio export (unit-testable).
abstract final class StudioVideoFilters {
  /// Builds the `-vf` chain for aspect + Fit/Fill. Never mutates the source.
  static String videoFilter({
    required int sourceWidth,
    required int sourceHeight,
    required StudioExportOptions options,
  }) {
    final targetRatio = options.aspect.aspectRatio;
    if (targetRatio == null) {
      final w = sourceWidth - (sourceWidth % 2);
      final h = sourceHeight - (sourceHeight % 2);
      return 'scale=${math.max(w, 2)}:${math.max(h, 2)}';
    }

    final out = outputSize(
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      targetRatio: targetRatio,
    );

    if (options.fitMode == StudioFitMode.fit) {
      // decrease + pad → letterbox/pillarbox, no crop.
      return 'scale=${out.width}:${out.height}:force_original_aspect_ratio=decrease,'
          'pad=${out.width}:${out.height}:(ow-iw)/2:(oh-ih)/2:black,'
          'setsar=1';
    }

    // increase + crop → fill frame, center crop.
    return 'scale=${out.width}:${out.height}:force_original_aspect_ratio=increase,'
        'crop=${out.width}:${out.height},'
        'setsar=1';
  }

  /// Target canvas size from source long edge, capped at 1920, even dimensions.
  static ({int width, int height}) outputSize({
    required int sourceWidth,
    required int sourceHeight,
    required double targetRatio,
  }) {
    final srcLong = math.max(sourceWidth, sourceHeight);
    var outW = 0;
    var outH = 0;

    if (targetRatio >= 1) {
      outW = srcLong;
      outH = (outW / targetRatio).round();
    } else {
      outH = srcLong;
      outW = (outH * targetRatio).round();
    }

    const maxEdge = 1920;
    final long = math.max(outW, outH);
    if (long > maxEdge) {
      final scale = maxEdge / long;
      outW = (outW * scale).round();
      outH = (outH * scale).round();
    }

    if (outW % 2 != 0) outW -= 1;
    if (outH % 2 != 0) outH -= 1;
    return (width: math.max(outW, 2), height: math.max(outH, 2));
  }

  /// True when the Fit filter string includes pad and never crop.
  static bool isFitNonCropping(String vf) =>
      vf.contains('force_original_aspect_ratio=decrease') &&
      vf.contains('pad=') &&
      !vf.contains('crop=');

  /// True when the Fill filter string crops after scale-up.
  static bool isFillCropping(String vf) =>
      vf.contains('force_original_aspect_ratio=increase') &&
      vf.contains('crop=');
}
