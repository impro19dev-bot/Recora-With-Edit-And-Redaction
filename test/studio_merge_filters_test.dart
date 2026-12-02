import 'package:flutter_test/flutter_test.dart';
import 'package:sh_rec/services/studio_merge_filters.dart';

void main() {
  group('StudioMergeFilters.targetCanvas', () {
    test('follows first clip aspect and caps long edge', () {
      final canvas = StudioMergeFilters.targetCanvas(
        firstWidth: 1170,
        firstHeight: 2532,
        allSizes: const [
          (width: 1170, height: 2532),
          (width: 1920, height: 1080),
        ],
      );
      expect(canvas.width / canvas.height, closeTo(1170 / 2532, 0.02));
      expect(
        canvas.width > canvas.height
            ? canvas.width
            : canvas.height,
        lessThanOrEqualTo(StudioMergeFilters.maxEdge),
      );
      expect(canvas.width.isEven, isTrue);
      expect(canvas.height.isEven, isTrue);
    });

    test('landscape first clip produces landscape canvas', () {
      final canvas = StudioMergeFilters.targetCanvas(
        firstWidth: 1920,
        firstHeight: 1080,
        allSizes: const [
          (width: 1920, height: 1080),
          (width: 1080, height: 1920),
        ],
      );
      expect(canvas.width > canvas.height, isTrue);
      expect(canvas.width / canvas.height, closeTo(16 / 9, 0.05));
    });
  });

  group('StudioMergeFilters.normalizeVideoFilter', () {
    test('Fit pads and never crops', () {
      final vf = StudioMergeFilters.normalizeVideoFilter(
        canvasWidth: 1080,
        canvasHeight: 1920,
      );
      expect(StudioMergeFilters.isNormalizeNonCropping(vf), isTrue);
      expect(vf.contains('fps=${StudioMergeFilters.targetFps}'), isTrue);
      expect(vf.contains('format=yuv420p'), isTrue);
    });
  });

  group('StudioMergeFilters.concatDemuxerList', () {
    test('writes escaped file lines', () {
      final list = StudioMergeFilters.concatDemuxerList([
        r"/tmp/a.mp4",
        r"/tmp/clip's.mp4",
      ]);
      expect(list, contains("file '/tmp/a.mp4'"));
      expect(list, contains(r"file '/tmp/clip'\''s.mp4'"));
    });
  });

  group('StudioMergeFilters.totalDuration', () {
    test('sums clip durations', () {
      final total = StudioMergeFilters.totalDuration(const [
        Duration(seconds: 3),
        Duration(milliseconds: 1500),
        Duration(seconds: 2),
      ]);
      expect(total, const Duration(milliseconds: 6500));
    });
  });
}
