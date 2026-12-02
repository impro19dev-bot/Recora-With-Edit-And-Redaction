import 'package:flutter/material.dart';

/// Real encode profiles applied in the ReplayKit Broadcast Extension.
enum RecordingPreset {
  high,
  standard,
  efficient,
}

extension RecordingPresetDetails on RecordingPreset {
  String get id => name;

  String get label => switch (this) {
        RecordingPreset.high => 'High',
        RecordingPreset.standard => 'Standard',
        RecordingPreset.efficient => 'Efficient',
      };

  String get subtitle => switch (this) {
        RecordingPreset.high =>
          'Best practical quality · HEVC when available · native resolution',
        RecordingPreset.standard =>
          'Balanced quality & size · H.264 · native resolution',
        RecordingPreset.efficient =>
          'Smaller files · up to 1280px long edge · ~30 fps cap',
      };

  /// Target average bitrate written to the extension (bits/sec).
  int get targetBitrate => switch (this) {
        RecordingPreset.high => 10000000,
        RecordingPreset.standard => 6000000,
        RecordingPreset.efficient => 3500000,
      };

  /// Long-edge cap; null keeps screen-native size.
  int? get maxLongEdge => switch (this) {
        RecordingPreset.high || RecordingPreset.standard => null,
        RecordingPreset.efficient => 1280,
      };

  bool get preferHEVC => this == RecordingPreset.high;

  String get hint => switch (this) {
        RecordingPreset.high => 'Saved with High quality settings.',
        RecordingPreset.standard => 'Saved with Standard quality settings.',
        RecordingPreset.efficient => 'Saved with Efficient quality settings.',
      };

  IconData get icon => switch (this) {
        RecordingPreset.high => Icons.high_quality_rounded,
        RecordingPreset.standard => Icons.tune_rounded,
        RecordingPreset.efficient => Icons.compress_rounded,
      };

  static RecordingPreset fromId(String? id) {
    return RecordingPreset.values.firstWhere(
      (p) => p.id == id,
      orElse: () => RecordingPreset.standard,
    );
  }
}
