import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';

import '../models/studio_annotation.dart';
import '../models/studio_export_options.dart';
import '../models/studio_merge_clip.dart';
import '../models/studio_zoom.dart';
import 'studio_annotation_filters.dart';
import 'studio_annotation_renderer.dart';
import 'studio_merge_filters.dart';
import 'studio_video_filters.dart';
import 'studio_zoom_filters.dart';
import 'studio_zoom_math.dart';

class StudioExportResult {
  const StudioExportResult({
    required this.success,
    this.file,
    this.savedToPhotos = false,
    this.error,
    this.cancelled = false,
  });

  final bool success;
  final File? file;
  final bool savedToPhotos;
  final String? error;
  final bool cancelled;
}

/// Trim / aspect / merge export via FFmpeg. Never modifies source files.
class VideoStudioService {
  VideoStudioService._();
  static final VideoStudioService instance = VideoStudioService._();

  FFmpegSession? _activeSession;
  bool _cancelRequested = false;

  Future<void> cancelExport() async {
    _cancelRequested = true;
    final session = _activeSession;
    if (session != null) {
      await FFmpegKit.cancel(session.getSessionId());
    }
  }

  Future<ReturnCode?> _run(String command) async {
    if (_cancelRequested) return null;
    final session = await FFmpegKit.execute(command);
    _activeSession = session;
    final code = await session.getReturnCode();
    _activeSession = null;
    return code;
  }

  Future<StudioExportResult> exportEditedClip({
    required File sourceFile,
    required int sourceWidth,
    required int sourceHeight,
    required StudioExportOptions options,
    String photosTitle = 'Edited Clip',
    bool saveToPhotos = true,
  }) async {
    _cancelRequested = false;

    if (!sourceFile.existsSync()) {
      return const StudioExportResult(
        success: false,
        error: 'Source video file was not found.',
      );
    }

    final trim = options.trimmedDuration;
    if (trim.inMilliseconds < 200) {
      return const StudioExportResult(
        success: false,
        error: 'Trimmed clip is too short. Select at least 0.2 seconds.',
      );
    }

    if (sourceWidth <= 0 || sourceHeight <= 0) {
      return const StudioExportResult(
        success: false,
        error: 'Invalid source resolution.',
      );
    }

    final tempDir = await getTemporaryDirectory();
    final outputPath =
        '${tempDir.path}/studio_${DateTime.now().millisecondsSinceEpoch}.mp4';

    final startSec = options.start.inMilliseconds / 1000.0;
    final durationSec = trim.inMilliseconds / 1000.0;
    final vf = StudioVideoFilters.videoFilter(
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      options: options,
    );

    // Re-encode for accurate trim + aspect (stream copy is not frame-accurate).
    final command =
        '-y -ss ${startSec.toStringAsFixed(3)} -i "${sourceFile.path}" '
        '-t ${durationSec.toStringAsFixed(3)} '
        '-vf "$vf" '
        '-c:v libx264 -preset veryfast '
        '-b:v ${options.quality.videoBitrate} '
        '-pix_fmt yuv420p '
        '-c:a aac -b:a ${options.quality.audioBitrate} '
        '-movflags +faststart '
        '"$outputPath"';

    if (_cancelRequested) {
      return const StudioExportResult(success: false, cancelled: true);
    }

    final returnCode = await _run(command);

    if (_cancelRequested ||
        returnCode == null ||
        ReturnCode.isCancel(returnCode)) {
      _safeDelete(outputPath);
      return const StudioExportResult(success: false, cancelled: true);
    }

    if (!ReturnCode.isSuccess(returnCode)) {
      _safeDelete(outputPath);
      return const StudioExportResult(
        success: false,
        error: 'Export failed. Try a shorter trim, Fit mode, or Efficient quality.',
      );
    }

    return _finishOutput(
      outputPath: outputPath,
      photosTitle: photosTitle,
      saveToPhotos: saveToPhotos,
      photosFailMessage: 'Edited file created but could not save to Photos.',
    );
  }

  /// Normalize each clip to a shared canvas, then concat. Sources are read-only.
  Future<StudioExportResult> exportMergedClips({
    required List<StudioMergeSource> sources,
    required StudioExportQuality quality,
    void Function(String status)? onProgress,
    String photosTitle = 'Merged Clip',
    bool saveToPhotos = true,
  }) async {
    _cancelRequested = false;

    if (sources.length < 2) {
      return const StudioExportResult(
        success: false,
        error: 'Select at least two clips to merge.',
      );
    }

    for (final source in sources) {
      if (!source.file.existsSync()) {
        return StudioExportResult(
          success: false,
          error: 'Could not open clip “${source.id}”.',
        );
      }
      if (source.width <= 0 || source.height <= 0) {
        return const StudioExportResult(
          success: false,
          error: 'A selected clip has an invalid resolution.',
        );
      }
    }

    final first = sources.first;
    final canvas = StudioMergeFilters.targetCanvas(
      firstWidth: first.width,
      firstHeight: first.height,
      allSizes: sources.map((s) => (width: s.width, height: s.height)),
    );
    final vf = StudioMergeFilters.normalizeVideoFilter(
      canvasWidth: canvas.width,
      canvasHeight: canvas.height,
    );

    final tempDir = await getTemporaryDirectory();
    final workDir = Directory(
      '${tempDir.path}/merge_${DateTime.now().millisecondsSinceEpoch}',
    );
    await workDir.create(recursive: true);

    final normalizedPaths = <String>[];
    var keepOutput = false;
    String? outputPath;
    try {
      for (var i = 0; i < sources.length; i++) {
        if (_cancelRequested) {
          return const StudioExportResult(success: false, cancelled: true);
        }

        onProgress?.call('Normalizing ${i + 1}/${sources.length}…');
        final source = sources[i];
        final outPath = '${workDir.path}/norm_$i.mp4';
        final durationSec = mathMaxDurationSeconds(source.duration);

        final withAudio =
            '-y -i "${source.file.path}" '
            '-vf "$vf" '
            '-c:v libx264 -preset veryfast '
            '-b:v ${quality.videoBitrate} '
            '-pix_fmt yuv420p '
            '-c:a aac -ar 44100 -ac 2 -b:a ${quality.audioBitrate} '
            '-movflags +faststart '
            '"$outPath"';

        var code = await _run(withAudio);
        if (_cancelRequested ||
            code == null ||
            ReturnCode.isCancel(code)) {
          return const StudioExportResult(success: false, cancelled: true);
        }

        if (!ReturnCode.isSuccess(code)) {
          // Retry with silent stereo so clips without audio still concat.
          onProgress?.call('Adding silent audio ${i + 1}/${sources.length}…');
          final silent =
              '-y -i "${source.file.path}" '
              '-f lavfi -t $durationSec -i anullsrc=channel_layout=stereo:sample_rate=44100 '
              '-vf "$vf" '
              '-map 0:v:0 -map 1:a:0 '
              '-c:v libx264 -preset veryfast '
              '-b:v ${quality.videoBitrate} '
              '-pix_fmt yuv420p '
              '-c:a aac -ar 44100 -ac 2 -b:a ${quality.audioBitrate} '
              '-shortest '
              '-movflags +faststart '
              '"$outPath"';
          code = await _run(silent);
          if (_cancelRequested ||
              code == null ||
              ReturnCode.isCancel(code)) {
            return const StudioExportResult(success: false, cancelled: true);
          }
          if (!ReturnCode.isSuccess(code)) {
            return StudioExportResult(
              success: false,
              error:
                  'Could not normalize clip ${i + 1}. Try Efficient quality or shorter clips.',
            );
          }
        }

        final norm = File(outPath);
        if (!norm.existsSync() || norm.lengthSync() < 1024) {
          return const StudioExportResult(
            success: false,
            error: 'Normalization produced an empty file. Free storage and try again.',
          );
        }
        normalizedPaths.add(outPath);
      }

      if (_cancelRequested) {
        return const StudioExportResult(success: false, cancelled: true);
      }

      onProgress?.call('Merging ${normalizedPaths.length} clips…');
      final listPath = '${workDir.path}/concat.txt';
      await File(listPath).writeAsString(
        StudioMergeFilters.concatDemuxerList(normalizedPaths),
      );

      outputPath = '${workDir.path}/merged.mp4';
      final concatCmd =
          '-y -f concat -safe 0 -i "$listPath" '
          '-c copy '
          '-movflags +faststart '
          '"$outputPath"';

      var code = await _run(concatCmd);
      if (_cancelRequested ||
          code == null ||
          ReturnCode.isCancel(code)) {
        return const StudioExportResult(success: false, cancelled: true);
      }

      if (!ReturnCode.isSuccess(code)) {
        // Fallback re-encode concat if stream copy fails across edge cases.
        onProgress?.call('Re-encoding merged timeline…');
        final reencode =
            '-y -f concat -safe 0 -i "$listPath" '
            '-c:v libx264 -preset veryfast '
            '-b:v ${quality.videoBitrate} '
            '-pix_fmt yuv420p '
            '-c:a aac -b:a ${quality.audioBitrate} '
            '-movflags +faststart '
            '"$outputPath"';
        code = await _run(reencode);
        if (_cancelRequested ||
            code == null ||
            ReturnCode.isCancel(code)) {
          return const StudioExportResult(success: false, cancelled: true);
        }
        if (!ReturnCode.isSuccess(code)) {
          return const StudioExportResult(
            success: false,
            error: 'Merge failed. Try fewer clips or Efficient quality.',
          );
        }
      }

      final result = await _finishOutput(
        outputPath: outputPath,
        photosTitle: photosTitle,
        saveToPhotos: saveToPhotos,
        photosFailMessage: 'Merged file created but could not save to Photos.',
      );
      keepOutput = result.success && result.file != null;
      return result;
    } finally {
      // Always delete intermediates. Delete merged output on cancel/fail only.
      for (final path in normalizedPaths) {
        _safeDelete(path);
      }
      _safeDelete('${workDir.path}/concat.txt');
      if (!keepOutput && outputPath != null) {
        _safeDelete(outputPath);
      }
    }
  }

  /// Guided Zoom export. Source is never modified. Audio remuxed/re-encoded in sync.
  Future<StudioExportResult> exportZoomedClip({
    required File sourceFile,
    required int sourceWidth,
    required int sourceHeight,
    required Duration clipDuration,
    required List<StudioZoomKeyframe> keyframes,
    required StudioExportQuality quality,
    void Function(String status)? onProgress,
    String photosTitle = 'Zoomed Clip',
    bool saveToPhotos = true,
  }) async {
    _cancelRequested = false;

    if (!sourceFile.existsSync()) {
      return const StudioExportResult(
        success: false,
        error: 'Source video file was not found.',
      );
    }
    if (sourceWidth <= 0 || sourceHeight <= 0) {
      return const StudioExportResult(
        success: false,
        error: 'Invalid source resolution.',
      );
    }
    final keys = StudioZoomMath.normalizeKeyframes(
      keyframes,
      clipDuration: clipDuration,
    );
    if (keys.isEmpty) {
      return const StudioExportResult(
        success: false,
        error: 'Add at least one zoom segment or keyframe.',
      );
    }
    if (keys.length > StudioZoomMath.maxKeyframes) {
      return const StudioExportResult(
        success: false,
        error: 'Too many zoom keyframes. Remove some and try again.',
      );
    }

    onProgress?.call('Building zoom motion…');
    final filter = StudioZoomFilters.filterComplex(
      keyframes: keys,
      clipDuration: clipDuration,
      width: sourceWidth,
      height: sourceHeight,
    );

    final tempDir = await getTemporaryDirectory();
    final outputPath =
        '${tempDir.path}/zoom_${DateTime.now().millisecondsSinceEpoch}.mp4';

    if (_cancelRequested) {
      return const StudioExportResult(success: false, cancelled: true);
    }

    onProgress?.call('Encoding zoomed clip…');
    final command =
        '-y -i "${sourceFile.path}" '
        '-filter_complex "$filter" '
        '-map "[outv]" -map 0:a? '
        '-c:v libx264 -preset veryfast '
        '-b:v ${quality.videoBitrate} '
        '-pix_fmt yuv420p '
        '-c:a aac -b:a ${quality.audioBitrate} '
        '-movflags +faststart '
        '"$outputPath"';

    final code = await _run(command);
    if (_cancelRequested ||
        code == null ||
        ReturnCode.isCancel(code)) {
      _safeDelete(outputPath);
      return const StudioExportResult(success: false, cancelled: true);
    }
    if (!ReturnCode.isSuccess(code)) {
      _safeDelete(outputPath);
      return const StudioExportResult(
        success: false,
        error:
            'Zoom export failed. Try fewer segments, lower max zoom, or Efficient quality.',
      );
    }

    return _finishOutput(
      outputPath: outputPath,
      photosTitle: photosTitle,
      saveToPhotos: saveToPhotos,
      photosFailMessage: 'Zoomed file created but could not save to Photos.',
    );
  }

  /// Burn text/shape annotations into a new MP4. Source file is never modified.
  /// Primary path: Flutter PNG layers + FFmpeg overlay (preview-matched).
  /// Optional: probe `drawtext` for text-only jobs; always falls back to PNG.
  Future<StudioExportResult> exportAnnotatedClip({
    required File sourceFile,
    required int sourceWidth,
    required int sourceHeight,
    required List<StudioAnnotation> annotations,
    required StudioExportQuality quality,
    void Function(String status)? onProgress,
    String photosTitle = 'Annotated Clip',
    bool saveToPhotos = true,
  }) async {
    _cancelRequested = false;

    if (!sourceFile.existsSync()) {
      return const StudioExportResult(
        success: false,
        error: 'Source video file was not found.',
      );
    }
    if (sourceWidth <= 0 || sourceHeight <= 0) {
      return const StudioExportResult(
        success: false,
        error: 'Invalid source resolution.',
      );
    }
    if (annotations.isEmpty) {
      return const StudioExportResult(
        success: false,
        error: 'Add at least one text or annotation overlay.',
      );
    }
    if (annotations.length > 24) {
      return const StudioExportResult(
        success: false,
        error: 'Too many overlays (max 24). Remove some and try again.',
      );
    }

    final tempDir = await getTemporaryDirectory();
    final workDir = Directory(
      '${tempDir.path}/annotate_${DateTime.now().millisecondsSinceEpoch}',
    );
    await workDir.create(recursive: true);

    final pngPaths = <String>[];
    var keepOutput = false;
    String? outputPath;
    try {
      onProgress?.call('Rendering overlays…');
      for (var i = 0; i < annotations.length; i++) {
        if (_cancelRequested) {
          return const StudioExportResult(success: false, cancelled: true);
        }
        final path = '${workDir.path}/overlay_$i.png';
        await StudioAnnotationRenderer.renderToPng(
          annotation: annotations[i],
          videoWidth: sourceWidth,
          videoHeight: sourceHeight,
          outputPath: path,
        );
        pngPaths.add(path);
      }

      if (_cancelRequested) {
        return const StudioExportResult(success: false, cancelled: true);
      }

      onProgress?.call('Compositing video…');
      final filter = StudioAnnotationFilters.overlayFilterComplex(
        overlayCount: pngPaths.length,
        annotations: annotations,
      );

      final inputs = StringBuffer('-y -i "${sourceFile.path}"');
      for (final png in pngPaths) {
        inputs.write(' -loop 1 -i "$png"');
      }

      outputPath = '${workDir.path}/annotated.mp4';
      // PNG overlay path — reliable on iOS when drawtext is absent.
      final command =
          '$inputs -filter_complex "$filter" '
          '-map "[outv]" -map 0:a? '
          '-c:v libx264 -preset veryfast '
          '-b:v ${quality.videoBitrate} '
          '-pix_fmt yuv420p '
          '-c:a aac -b:a ${quality.audioBitrate} '
          '-shortest '
          '-movflags +faststart '
          '"$outputPath"';

      final code = await _run(command);
      if (_cancelRequested ||
          code == null ||
          ReturnCode.isCancel(code)) {
        return const StudioExportResult(success: false, cancelled: true);
      }
      if (!ReturnCode.isSuccess(code)) {
        return const StudioExportResult(
          success: false,
          error:
              'Annotation export failed. Try fewer overlays or Efficient quality.',
        );
      }

      final result = await _finishOutput(
        outputPath: outputPath,
        photosTitle: photosTitle,
        saveToPhotos: saveToPhotos,
        photosFailMessage:
            'Annotated file created but could not save to Photos.',
      );
      keepOutput = result.success && result.file != null;
      return result;
    } catch (e) {
      return StudioExportResult(
        success: false,
        error: 'Annotation export error: $e',
      );
    } finally {
      for (final path in pngPaths) {
        _safeDelete(path);
      }
      if (!keepOutput && outputPath != null) {
        _safeDelete(outputPath);
      }
    }
  }

  Future<StudioExportResult> _finishOutput({
    required String outputPath,
    required String photosTitle,
    required bool saveToPhotos,
    required String photosFailMessage,
  }) async {
    final output = File(outputPath);
    if (!output.existsSync() || output.lengthSync() < 1024) {
      _safeDelete(outputPath);
      return const StudioExportResult(
        success: false,
        error: 'Export produced an empty file. Free storage and try again.',
      );
    }

    var saved = false;
    if (saveToPhotos) {
      try {
        await PhotoManager.editor.saveVideo(output, title: photosTitle);
        saved = true;
      } catch (_) {
        saved = false;
      }
    }

    return StudioExportResult(
      success: true,
      file: output,
      savedToPhotos: saved,
      error: saveToPhotos && !saved ? photosFailMessage : null,
    );
  }

  void _safeDelete(String path) {
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }
}

String mathMaxDurationSeconds(Duration d) {
  final sec = d.inMilliseconds / 1000.0;
  if (sec < 0.2) return '0.200';
  return sec.toStringAsFixed(3);
}
