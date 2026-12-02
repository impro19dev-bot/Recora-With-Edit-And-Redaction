import 'package:flutter/material.dart';

enum StudioAspectPreset {
  original,
  vertical916,
  landscape169,
  square11,
}

enum StudioFitMode {
  /// Scale inside target; letterbox/pillarbox (no crop).
  fit,

  /// Scale to fill target; center crop.
  fill,
}

enum StudioExportQuality {
  high,
  standard,
  efficient,
}

extension StudioAspectPresetDetails on StudioAspectPreset {
  String get label => switch (this) {
        StudioAspectPreset.original => 'Original',
        StudioAspectPreset.vertical916 => '9:16',
        StudioAspectPreset.landscape169 => '16:9',
        StudioAspectPreset.square11 => '1:1',
      };

  String get subtitle => switch (this) {
        StudioAspectPreset.original => 'Keep source aspect ratio',
        StudioAspectPreset.vertical916 => 'Stories / Reels / TikTok',
        StudioAspectPreset.landscape169 => 'YouTube / landscape',
        StudioAspectPreset.square11 => 'Feed square',
      };

  /// Null means keep source ratio.
  double? get aspectRatio => switch (this) {
        StudioAspectPreset.original => null,
        StudioAspectPreset.vertical916 => 9 / 16,
        StudioAspectPreset.landscape169 => 16 / 9,
        StudioAspectPreset.square11 => 1,
      };

  IconData get icon => switch (this) {
        StudioAspectPreset.original => Icons.crop_original,
        StudioAspectPreset.vertical916 => Icons.stay_current_portrait,
        StudioAspectPreset.landscape169 => Icons.stay_current_landscape,
        StudioAspectPreset.square11 => Icons.crop_square,
      };
}

extension StudioFitModeDetails on StudioFitMode {
  String get label => switch (this) {
        StudioFitMode.fit => 'Fit',
        StudioFitMode.fill => 'Fill',
      };

  String get subtitle => switch (this) {
        StudioFitMode.fit => 'No crop — pad with black bars if needed',
        StudioFitMode.fill => 'Fill frame — may crop edges',
      };
}

extension StudioExportQualityDetails on StudioExportQuality {
  String get label => switch (this) {
        StudioExportQuality.high => 'High',
        StudioExportQuality.standard => 'Standard',
        StudioExportQuality.efficient => 'Efficient',
      };

  /// Video bitrate hints for FFmpeg (bits/sec).
  int get videoBitrate => switch (this) {
        StudioExportQuality.high => 8000000,
        StudioExportQuality.standard => 4500000,
        StudioExportQuality.efficient => 2500000,
      };

  int get audioBitrate => switch (this) {
        StudioExportQuality.high => 192000,
        StudioExportQuality.standard => 128000,
        StudioExportQuality.efficient => 96000,
      };
}

class StudioExportOptions {
  const StudioExportOptions({
    required this.aspect,
    required this.fitMode,
    required this.quality,
    required this.start,
    required this.end,
  });

  final StudioAspectPreset aspect;
  final StudioFitMode fitMode;
  final StudioExportQuality quality;
  final Duration start;
  final Duration end;

  Duration get trimmedDuration {
    final ms = end.inMilliseconds - start.inMilliseconds;
    return Duration(milliseconds: ms.clamp(0, 1 << 31));
  }
}
