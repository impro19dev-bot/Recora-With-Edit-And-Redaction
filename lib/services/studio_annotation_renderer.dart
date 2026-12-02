import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/studio_annotation.dart';
import 'studio_annotation_geometry.dart';

/// Renders annotations to transparent full-frame PNGs for FFmpeg overlay.
/// Primary export path (preview-matched). Used instead of FFmpeg `drawtext`
/// when that filter is unavailable in the mobile kit — which is the common case.
abstract final class StudioAnnotationRenderer {
  /// Preferred iOS system-like sans for consistent preview/export.
  static const String fontFamily = '.SF UI Text';

  static Future<File> renderToPng({
    required StudioAnnotation annotation,
    required int videoWidth,
    required int videoHeight,
    required String outputPath,
  }) async {
    final w = math.max(videoWidth, 2);
    final h = math.max(videoHeight, 2);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Size(w.toDouble(), h.toDouble());

    switch (annotation.type) {
      case StudioAnnotationType.text:
        _drawText(canvas, annotation, size);
      case StudioAnnotationType.arrow:
        _drawArrow(canvas, annotation, size);
      case StudioAnnotationType.rectangle:
        _drawRect(canvas, annotation, size, filled: false);
      case StudioAnnotationType.circle:
        _drawCircle(canvas, annotation, size);
      case StudioAnnotationType.highlight:
        _drawRect(canvas, annotation, size, filled: true);
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(w, h);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    image.dispose();

    if (bytes == null) {
      throw StateError('Failed to encode annotation PNG.');
    }
    final file = File(outputPath);
    await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    return file;
  }

  static void _drawText(Canvas canvas, StudioAnnotation a, Size size) {
    final rect = StudioAnnotationGeometry.pixelRect(a, size);
    final fontSize = StudioAnnotationGeometry.fontSizePx(a, size.height);
    final outline = StudioAnnotationGeometry.outlinePx(a, size.height);

    if (a.backgroundColor != null) {
      final bg = RRect.fromRectAndRadius(
        rect,
        Radius.circular(fontSize * 0.25),
      );
      canvas.drawRRect(bg, Paint()..color = a.backgroundColor!);
    }

    final align = StudioAnnotationGeometry.textAlign(a.align);
    final painter = TextPainter(
      text: TextSpan(
        text: a.text,
        style: TextStyle(
          fontFamily: fontFamily,
          fontSize: fontSize,
          fontWeight: a.fontWeight,
          color: a.color,
          shadows: outline > 0
              ? [
                  Shadow(
                    color: a.outlineColor,
                    blurRadius: outline,
                  ),
                ]
              : null,
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
      maxLines: 6,
      ellipsis: '…',
    )..layout(maxWidth: math.max(rect.width - 12, 8));

    // Stroke outline via multiple offsets for export reliability.
    if (outline > 0) {
      final strokePainter = TextPainter(
        text: TextSpan(
          text: a.text,
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: fontSize,
            fontWeight: a.fontWeight,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = outline * 2
              ..color = a.outlineColor,
          ),
        ),
        textAlign: align,
        textDirection: TextDirection.ltr,
        maxLines: 6,
        ellipsis: '…',
      )..layout(maxWidth: math.max(rect.width - 12, 8));
      final origin = _textOrigin(rect, strokePainter, align);
      strokePainter.paint(canvas, origin);
    }

    final origin = _textOrigin(rect, painter, align);
    painter.paint(canvas, origin);
  }

  static Offset _textOrigin(Rect rect, TextPainter painter, TextAlign align) {
    final dx = switch (align) {
      TextAlign.left || TextAlign.start => rect.left + 6,
      TextAlign.right || TextAlign.end => rect.right - painter.width - 6,
      _ => rect.left + (rect.width - painter.width) / 2,
    };
    final dy = rect.top + (rect.height - painter.height) / 2;
    return Offset(dx, dy);
  }

  static void _drawRect(
    Canvas canvas,
    StudioAnnotation a,
    Size size, {
    required bool filled,
  }) {
    final rect = StudioAnnotationGeometry.pixelRect(a, size);
    final stroke = StudioAnnotationGeometry.strokePx(a, size.height);
    if (filled) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        Paint()..color = a.color,
      );
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        Paint()
          ..color = a.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
    }
  }

  static void _drawCircle(Canvas canvas, StudioAnnotation a, Size size) {
    final rect = StudioAnnotationGeometry.pixelRect(a, size);
    final stroke = StudioAnnotationGeometry.strokePx(a, size.height);
    canvas.drawOval(
      rect,
      Paint()
        ..color = a.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
  }

  static void _drawArrow(Canvas canvas, StudioAnnotation a, Size size) {
    final p1 = StudioAnnotationGeometry.pixelPoint(a.left, a.top, size);
    final p2 = StudioAnnotationGeometry.pixelPoint(a.x2, a.y2, size);
    final stroke = StudioAnnotationGeometry.strokePx(a, size.height);
    final paint = Paint()
      ..color = a.color
      ..strokeWidth = stroke
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(p1, p2, paint);

    final angle = math.atan2(p2.dy - p1.dy, p2.dx - p1.dx);
    const headLenFactor = 14.0;
    final head = stroke * 2.2 + headLenFactor;
    final path = Path()
      ..moveTo(p2.dx, p2.dy)
      ..lineTo(
        p2.dx - head * math.cos(angle - math.pi / 6),
        p2.dy - head * math.sin(angle - math.pi / 6),
      )
      ..moveTo(p2.dx, p2.dy)
      ..lineTo(
        p2.dx - head * math.cos(angle + math.pi / 6),
        p2.dy - head * math.sin(angle + math.pi / 6),
      );
    canvas.drawPath(path, paint);
  }

}
