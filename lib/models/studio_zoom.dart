import 'package:uuid/uuid.dart';

enum StudioZoomEase {
  linear,
  easeInOut,
}

/// One keyframe on the Guided Zoom track (normalized center 0–1, scale ≥ 1).
class StudioZoomKeyframe {
  StudioZoomKeyframe({
    String? id,
    required this.time,
    required this.scale,
    this.centerX = 0.5,
    this.centerY = 0.5,
    this.ease = StudioZoomEase.easeInOut,
  }) : id = id ?? const Uuid().v4();

  final String id;
  final Duration time;
  final double scale;
  final double centerX;
  final double centerY;

  /// Easing used when interpolating **from this keyframe to the next**.
  final StudioZoomEase ease;

  StudioZoomKeyframe copyWith({
    Duration? time,
    double? scale,
    double? centerX,
    double? centerY,
    StudioZoomEase? ease,
  }) {
    return StudioZoomKeyframe(
      id: id,
      time: time ?? this.time,
      scale: scale ?? this.scale,
      centerX: centerX ?? this.centerX,
      centerY: centerY ?? this.centerY,
      ease: ease ?? this.ease,
    );
  }
}

/// Independent zoom segment (guided in → hold → out), expandable to keyframes.
class StudioZoomSegment {
  StudioZoomSegment({
    String? id,
    required this.start,
    required this.end,
    this.peakScale = 2.0,
    this.centerX = 0.5,
    this.centerY = 0.5,
    this.easeIn = StudioZoomEase.easeInOut,
    this.easeOut = StudioZoomEase.easeInOut,
    this.returnToNormal = true,
  }) : id = id ?? const Uuid().v4();

  final String id;
  final Duration start;
  final Duration end;
  final double peakScale;
  final double centerX;
  final double centerY;
  final StudioZoomEase easeIn;
  final StudioZoomEase easeOut;
  final bool returnToNormal;

  Duration get duration {
    final ms = end.inMilliseconds - start.inMilliseconds;
    return Duration(milliseconds: ms.clamp(0, 1 << 31));
  }

  StudioZoomSegment copyWith({
    Duration? start,
    Duration? end,
    double? peakScale,
    double? centerX,
    double? centerY,
    StudioZoomEase? easeIn,
    StudioZoomEase? easeOut,
    bool? returnToNormal,
  }) {
    return StudioZoomSegment(
      id: id,
      start: start ?? this.start,
      end: end ?? this.end,
      peakScale: peakScale ?? this.peakScale,
      centerX: centerX ?? this.centerX,
      centerY: centerY ?? this.centerY,
      easeIn: easeIn ?? this.easeIn,
      easeOut: easeOut ?? this.easeOut,
      returnToNormal: returnToNormal ?? this.returnToNormal,
    );
  }
}

/// Sampled transform at a point in time (shared by preview + export math).
class StudioZoomSample {
  const StudioZoomSample({
    required this.scale,
    required this.centerX,
    required this.centerY,
  });

  final double scale;
  final double centerX;
  final double centerY;
}
