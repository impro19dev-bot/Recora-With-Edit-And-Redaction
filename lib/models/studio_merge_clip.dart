import 'dart:io';

import 'package:photo_manager/photo_manager.dart';

import 'studio_media_ref.dart';

/// One clip in a Phase 3B-1 merge timeline (order = list index).
class StudioMergeClip {
  const StudioMergeClip({
    required this.id,
    required this.title,
    required this.width,
    required this.height,
    required this.duration,
    required this.media,
  });

  final String id;
  final String title;
  final int width;
  final int height;
  final Duration duration;
  final StudioMediaRef media;

  /// Back-compat for call sites that still expect an [AssetEntity].
  AssetEntity? get asset => media.asset;

  factory StudioMergeClip.fromAsset(AssetEntity asset) {
    final media = StudioMediaRef.fromAsset(asset);
    return StudioMergeClip(
      id: media.id,
      title: media.title,
      width: media.width,
      height: media.height,
      duration: media.duration,
      media: media,
    );
  }

  factory StudioMergeClip.fromMedia(StudioMediaRef media) {
    return StudioMergeClip(
      id: media.id,
      title: media.title,
      width: media.width,
      height: media.height,
      duration: media.duration,
      media: media,
    );
  }

  StudioMergeClip copyWith({
    String? title,
    int? width,
    int? height,
    Duration? duration,
  }) {
    return StudioMergeClip(
      id: id,
      title: title ?? this.title,
      width: width ?? this.width,
      height: height ?? this.height,
      duration: duration ?? this.duration,
      media: media,
    );
  }
}

/// Resolved local file ready for FFmpeg (never the Photos write target).
class StudioMergeSource {
  const StudioMergeSource({
    required this.id,
    required this.file,
    required this.width,
    required this.height,
    required this.duration,
  });

  final String id;
  final File file;
  final int width;
  final int height;
  final Duration duration;
}
