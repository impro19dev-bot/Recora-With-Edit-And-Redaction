import 'dart:math' as math;

/// Pure helpers for Phase 3B-1 merge normalize + concat (unit-testable).
abstract final class StudioMergeFilters {
  static const int maxEdge = 1920;
  static const int targetFps = 30;

  /// Canvas follows the first clip’s aspect; long edge from the largest source
  /// long-edge (capped). All clips are Fit-padded into this canvas.
  static ({int width, int height}) targetCanvas({
    required int firstWidth,
    required int firstHeight,
    required Iterable<({int width, int height})> allSizes,
  }) {
    final safeFirstW = math.max(firstWidth, 2);
    final safeFirstH = math.max(firstHeight, 2);
    final aspect = safeFirstW / safeFirstH;

    var longEdge = 0;
    for (final size in allSizes) {
      longEdge = math.max(longEdge, math.max(size.width, size.height));
    }
    longEdge = math.max(longEdge, math.max(safeFirstW, safeFirstH));
    if (longEdge > maxEdge) longEdge = maxEdge;

    late int outW;
    late int outH;
    if (aspect >= 1) {
      outW = longEdge;
      outH = (outW / aspect).round();
    } else {
      outH = longEdge;
      outW = (outH * aspect).round();
    }

    if (outW % 2 != 0) outW -= 1;
    if (outH % 2 != 0) outH -= 1;
    return (width: math.max(outW, 2), height: math.max(outH, 2));
  }

  /// Fit (no crop) + fixed fps + yuv420p for concat compatibility.
  static String normalizeVideoFilter({
    required int canvasWidth,
    required int canvasHeight,
  }) {
    return 'scale=$canvasWidth:$canvasHeight:force_original_aspect_ratio=decrease,'
        'pad=$canvasWidth:$canvasHeight:(ow-iw)/2:(oh-ih)/2:black,'
        'setsar=1,fps=$targetFps,format=yuv420p';
  }

  /// Concat demuxer list body (`file '…'` lines). Paths must be escaped.
  static String concatDemuxerList(Iterable<String> absolutePaths) {
    final buffer = StringBuffer();
    for (final path in absolutePaths) {
      buffer.writeln("file '${escapeConcatPath(path)}'");
    }
    return buffer.toString();
  }

  /// Escape single quotes for FFmpeg concat demuxer file lines.
  static String escapeConcatPath(String path) => path.replaceAll("'", r"'\''");

  static Duration totalDuration(Iterable<Duration> durations) {
    var ms = 0;
    for (final d in durations) {
      ms += d.inMilliseconds;
    }
    return Duration(milliseconds: ms);
  }

  static bool isNormalizeNonCropping(String vf) =>
      vf.contains('force_original_aspect_ratio=decrease') &&
      vf.contains('pad=') &&
      !vf.contains('crop=');
}
