import 'package:flutter_test/flutter_test.dart';
import 'package:sh_rec/models/studio_zoom.dart';
import 'package:sh_rec/services/studio_zoom_filters.dart';
import 'package:sh_rec/services/studio_zoom_math.dart';

void main() {
  group('StudioZoomMath', () {
    test('maxScaleForResolution caps at 4 and respects crop floor', () {
      expect(
        StudioZoomMath.maxScaleForResolution(1080, 1920),
        closeTo(4.0, 0.01),
      );
      expect(
        StudioZoomMath.maxScaleForResolution(8, 8),
        closeTo(4.0, 0.01),
      );
      expect(
        StudioZoomMath.maxScaleForResolution(4, 4),
        closeTo(2.0, 0.01),
      );
    });

    test('easeInOut is smoothstep endpoints', () {
      expect(StudioZoomMath.easeProgress(0, StudioZoomEase.easeInOut), 0);
      expect(StudioZoomMath.easeProgress(1, StudioZoomEase.easeInOut), 1);
      expect(
        StudioZoomMath.easeProgress(0.5, StudioZoomEase.easeInOut),
        closeTo(0.5, 0.001),
      );
      expect(
        StudioZoomMath.easeProgress(0.5, StudioZoomEase.linear),
        closeTo(0.5, 0.001),
      );
    });

    test('sampleAt lerps scale and center between keyframes', () {
      final keys = [
        StudioZoomKeyframe(
          time: Duration.zero,
          scale: 1,
          centerX: 0.5,
          centerY: 0.5,
          ease: StudioZoomEase.linear,
        ),
        StudioZoomKeyframe(
          time: const Duration(seconds: 2),
          scale: 3,
          centerX: 0.2,
          centerY: 0.8,
          ease: StudioZoomEase.linear,
        ),
      ];
      final mid = StudioZoomMath.sampleAt(
        keys,
        const Duration(seconds: 1),
      );
      expect(mid.scale, closeTo(2.0, 0.001));
      expect(mid.centerX, closeTo(0.35, 0.001));
      expect(mid.centerY, closeTo(0.65, 0.001));
    });

    test('keyframesFromSegment returns to 1x when requested', () {
      final seg = StudioZoomSegment(
        start: Duration.zero,
        end: const Duration(seconds: 3),
        peakScale: 2.5,
        returnToNormal: true,
      );
      final keys = StudioZoomMath.keyframesFromSegment(
        seg,
        clipDuration: const Duration(seconds: 10),
      );
      expect(keys.first.scale, 1.0);
      expect(keys.last.scale, 1.0);
      expect(keys.any((k) => (k.scale - 2.5).abs() < 0.001), isTrue);
    });

    test('cropRect stays inside frame with even sizes', () {
      final sample = const StudioZoomSample(
        scale: 2,
        centerX: 0.5,
        centerY: 0.5,
      );
      final crop = StudioZoomMath.cropRect(
        sample: sample,
        width: 1080,
        height: 1920,
      );
      expect(crop.left + crop.width, lessThanOrEqualTo(1080));
      expect(crop.top + crop.height, lessThanOrEqualTo(1920));
      expect(crop.width.round().isEven, isTrue);
      expect(crop.height.round().isEven, isTrue);
    });
  });

  group('StudioZoomFilters', () {
    test('filterComplex includes zoompan or crop and outv', () {
      final keys = [
        StudioZoomKeyframe(
          time: Duration.zero,
          scale: 1,
          ease: StudioZoomEase.easeInOut,
        ),
        StudioZoomKeyframe(
          time: const Duration(seconds: 2),
          scale: 2,
          centerX: 0.4,
          centerY: 0.4,
          ease: StudioZoomEase.easeInOut,
        ),
        StudioZoomKeyframe(
          time: const Duration(seconds: 4),
          scale: 1,
          ease: StudioZoomEase.linear,
        ),
      ];
      final filter = StudioZoomFilters.filterComplex(
        keyframes: keys,
        clipDuration: const Duration(seconds: 5),
        width: 1080,
        height: 1920,
      );
      expect(filter, contains('[outv]'));
      expect(
        filter.contains('zoompan=') || filter.contains('crop='),
        isTrue,
      );
      expect(filter, contains('concat='));
    });

    test('empty keyframes still produces stable scale graph', () {
      final filter = StudioZoomFilters.filterComplex(
        keyframes: const [],
        clipDuration: const Duration(seconds: 2),
        width: 1280,
        height: 720,
      );
      expect(filter, contains('[outv]'));
      expect(filter, contains('scale='));
    });
  });
}
