import 'package:flutter_test/flutter_test.dart';
import 'package:sh_rec/models/studio_export_options.dart';
import 'package:sh_rec/services/studio_video_filters.dart';

void main() {
  group('StudioExportOptions.trimmedDuration', () {
    test('computes end minus start', () {
      const options = StudioExportOptions(
        aspect: StudioAspectPreset.original,
        fitMode: StudioFitMode.fit,
        quality: StudioExportQuality.standard,
        start: Duration(seconds: 2),
        end: Duration(seconds: 7, milliseconds: 500),
      );
      expect(options.trimmedDuration, const Duration(milliseconds: 5500));
    });

    test('clamps inverted range to zero', () {
      const options = StudioExportOptions(
        aspect: StudioAspectPreset.original,
        fitMode: StudioFitMode.fit,
        quality: StudioExportQuality.standard,
        start: Duration(seconds: 5),
        end: Duration(seconds: 2),
      );
      expect(options.trimmedDuration, Duration.zero);
    });
  });

  group('StudioVideoFilters', () {
    test('Original keeps even source dimensions without crop/pad', () {
      const options = StudioExportOptions(
        aspect: StudioAspectPreset.original,
        fitMode: StudioFitMode.fit,
        quality: StudioExportQuality.high,
        start: Duration.zero,
        end: Duration(seconds: 1),
      );
      final vf = StudioVideoFilters.videoFilter(
        sourceWidth: 1170,
        sourceHeight: 2532,
        options: options,
      );
      expect(vf, 'scale=1170:2532');
      expect(vf.contains('crop='), isFalse);
      expect(vf.contains('pad='), isFalse);
    });

    test('9:16 Fit uses pad and never crop', () {
      const options = StudioExportOptions(
        aspect: StudioAspectPreset.vertical916,
        fitMode: StudioFitMode.fit,
        quality: StudioExportQuality.standard,
        start: Duration.zero,
        end: Duration(seconds: 3),
      );
      // Landscape source → vertical Fit must pillarbox, not crop.
      final vf = StudioVideoFilters.videoFilter(
        sourceWidth: 1920,
        sourceHeight: 1080,
        options: options,
      );
      expect(StudioVideoFilters.isFitNonCropping(vf), isTrue);
      final size = StudioVideoFilters.outputSize(
        sourceWidth: 1920,
        sourceHeight: 1080,
        targetRatio: 9 / 16,
      );
      expect(size.width / size.height, closeTo(9 / 16, 0.02));
      expect(size.width.isEven, isTrue);
      expect(size.height.isEven, isTrue);
    });

    test('16:9 Fill uses crop after scale-up', () {
      const options = StudioExportOptions(
        aspect: StudioAspectPreset.landscape169,
        fitMode: StudioFitMode.fill,
        quality: StudioExportQuality.efficient,
        start: Duration.zero,
        end: Duration(seconds: 2),
      );
      final vf = StudioVideoFilters.videoFilter(
        sourceWidth: 1080,
        sourceHeight: 1920,
        options: options,
      );
      expect(StudioVideoFilters.isFillCropping(vf), isTrue);
      expect(vf.contains('pad='), isFalse);
    });

    test('1:1 output size is square and even', () {
      final size = StudioVideoFilters.outputSize(
        sourceWidth: 1170,
        sourceHeight: 2532,
        targetRatio: 1,
      );
      expect(size.width, size.height);
      expect(size.width.isEven, isTrue);
    });

    test('long edge is capped at 1920', () {
      final size = StudioVideoFilters.outputSize(
        sourceWidth: 3840,
        sourceHeight: 2160,
        targetRatio: 16 / 9,
      );
      expect(mathMax(size.width, size.height), lessThanOrEqualTo(1920));
      expect(size.width / size.height, closeTo(16 / 9, 0.02));
    });

    test('quality bitrates are distinct and ordered', () {
      expect(
        StudioExportQuality.high.videoBitrate >
            StudioExportQuality.standard.videoBitrate,
        isTrue,
      );
      expect(
        StudioExportQuality.standard.videoBitrate >
            StudioExportQuality.efficient.videoBitrate,
        isTrue,
      );
      expect(
        StudioExportQuality.high.audioBitrate >
            StudioExportQuality.efficient.audioBitrate,
        isTrue,
      );
    });
  });
}

int mathMax(int a, int b) => a > b ? a : b;
