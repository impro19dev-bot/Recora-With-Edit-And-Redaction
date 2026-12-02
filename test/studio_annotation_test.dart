import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sh_rec/models/studio_annotation.dart';
import 'package:sh_rec/services/studio_annotation_filters.dart';
import 'package:sh_rec/services/studio_annotation_geometry.dart';

void main() {
  group('StudioAnnotationGeometry', () {
    test('clampBox keeps overlay inside frame', () {
      final a = StudioAnnotation(
        type: StudioAnnotationType.rectangle,
        start: Duration.zero,
        end: const Duration(seconds: 2),
        left: 0.1,
        top: 0.1,
        width: 0.3,
        height: 0.2,
      );
      final moved = StudioAnnotationGeometry.clampBox(
        a,
        left: 0.95,
        top: -0.2,
        width: 0.3,
        height: 0.2,
      );
      expect(moved.left + moved.width, lessThanOrEqualTo(1.0));
      expect(moved.top, greaterThanOrEqualTo(0.0));
      expect(moved.width, greaterThanOrEqualTo(StudioAnnotationGeometry.minBox));
    });

    test('clampTiming enforces minimum duration', () {
      final a = StudioAnnotation(
        type: StudioAnnotationType.text,
        start: Duration.zero,
        end: const Duration(seconds: 5),
      );
      final timed = StudioAnnotationGeometry.clampTiming(
        a,
        start: const Duration(seconds: 2),
        end: const Duration(milliseconds: 2100),
        clipDuration: const Duration(seconds: 10),
      );
      expect(
        timed.end.inMilliseconds - timed.start.inMilliseconds,
        greaterThanOrEqualTo(StudioAnnotationGeometry.minDurationMs),
      );
    });

    test('enableExpression formats seconds for FFmpeg', () {
      final expr = StudioAnnotationGeometry.enableExpression(
        const Duration(milliseconds: 1500),
        const Duration(seconds: 4),
      );
      expect(expr, "between(t\\,1.500\\,4.000)");
    });

    test('visibleAt respects start/end window', () {
      final a = StudioAnnotation(
        type: StudioAnnotationType.highlight,
        start: const Duration(seconds: 1),
        end: const Duration(seconds: 3),
      );
      expect(a.visibleAt(const Duration(milliseconds: 500)), isFalse);
      expect(a.visibleAt(const Duration(seconds: 2)), isTrue);
      expect(a.visibleAt(const Duration(seconds: 4)), isFalse);
    });

    test('pixelRect scales with portrait and landscape sizes', () {
      final a = StudioAnnotation(
        type: StudioAnnotationType.rectangle,
        start: Duration.zero,
        end: const Duration(seconds: 1),
        left: 0.25,
        top: 0.25,
        width: 0.5,
        height: 0.5,
      );
      final portrait = StudioAnnotationGeometry.pixelRect(
        a,
        const Size(1080, 1920),
      );
      final landscape = StudioAnnotationGeometry.pixelRect(
        a,
        const Size(1920, 1080),
      );
      expect(portrait.left, closeTo(270, 0.1));
      expect(portrait.top, closeTo(480, 0.1));
      expect(landscape.left, closeTo(480, 0.1));
      expect(landscape.top, closeTo(270, 0.1));
    });
  });

  group('StudioAnnotationFilters', () {
    test('overlayFilterComplex chains timed overlays', () {
      final annotations = [
        StudioAnnotation(
          type: StudioAnnotationType.text,
          start: Duration.zero,
          end: const Duration(seconds: 2),
          text: 'A',
        ),
        StudioAnnotation(
          type: StudioAnnotationType.arrow,
          start: const Duration(seconds: 1),
          end: const Duration(seconds: 3),
        ),
      ];
      final filter = StudioAnnotationFilters.overlayFilterComplex(
        overlayCount: 2,
        annotations: annotations,
      );
      expect(filter, contains('[0:v][1:v] overlay=0:0'));
      expect(filter, contains('[2:v] overlay=0:0'));
      expect(filter, contains('[outv]'));
      expect(filter, contains('between(t\\,0.000\\,2.000)'));
      expect(filter, contains('between(t\\,1.000\\,3.000)'));
    });

    test('empty overlays returns null graph passthrough', () {
      final filter = StudioAnnotationFilters.overlayFilterComplex(
        overlayCount: 0,
        annotations: const [],
      );
      expect(filter, contains('[outv]'));
    });
  });
}
