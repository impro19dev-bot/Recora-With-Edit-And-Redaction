import 'dart:io';
import 'dart:typed_data';

import 'package:photo_manager/photo_manager.dart';
import 'package:video_thumbnail/video_thumbnail.dart';

/// Local or Photos-backed clip for studio editors.
///
/// Production flows always use [StudioMediaRef.fromAsset].
/// Debug / visual-QA entrypoints may use [StudioMediaRef.fromFile].
class StudioMediaRef {
  StudioMediaRef._({
    required this.id,
    required this.title,
    required this.width,
    required this.height,
    required this.duration,
    this.asset,
    this.localFile,
  }) : assert(asset != null || localFile != null);

  factory StudioMediaRef.fromAsset(AssetEntity asset) {
    final seconds = asset.duration;
    return StudioMediaRef._(
      id: asset.id,
      title: asset.title?.trim().isNotEmpty == true
          ? asset.title!.trim()
          : 'Clip',
      width: asset.width,
      height: asset.height,
      duration: Duration(seconds: seconds < 0 ? 0 : seconds),
      asset: asset,
    );
  }

  factory StudioMediaRef.fromFile({
    required File file,
    required String title,
    required String id,
    int width = 0,
    int height = 0,
    Duration duration = Duration.zero,
  }) {
    return StudioMediaRef._(
      id: id,
      title: title,
      width: width,
      height: height,
      duration: duration,
      localFile: file,
    );
  }

  final String id;
  final String title;
  final int width;
  final int height;
  final Duration duration;
  final AssetEntity? asset;
  final File? localFile;

  Future<File?> resolveFile() async {
    final local = localFile;
    if (local != null) return local;
    return asset?.file;
  }

  Future<Uint8List?> thumbnailBytes({int size = 120}) async {
    final a = asset;
    if (a != null) {
      return a.thumbnailDataWithSize(ThumbnailSize(size, size));
    }
    final file = localFile;
    if (file == null) return null;
    return VideoThumbnail.thumbnailData(
      video: file.path,
      imageFormat: ImageFormat.JPEG,
      maxWidth: size,
      quality: 70,
    );
  }
}
