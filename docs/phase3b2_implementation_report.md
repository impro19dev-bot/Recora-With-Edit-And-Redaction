# Phase 3B-2 — Professional Text & Annotations Implementation Report

**Date:** 2026-11-20  
**Scope:** Timed text + shape annotations with preview editing and FFmpeg export  
**Phase 3B-3 Guided Zoom:** Not started  
**Physical iPhone testing:** **Not executed** (not claimed passed)

### Verification policy
Physical-device testing remains mandatory before App Store release. 3A/3B-1/3B-2 device items stay open.

---

## Features implemented

1. **Multiple text overlays** — editable text, size, color, alignment, outline, optional background pill  
2. **Annotation tools** — arrow, rectangle, circle, highlight  
3. **Direct manipulation** — drag move; corner resize; arrow endpoint drag on preview  
4. **Per-overlay timing** — independent start/end via RangeSlider (min 200 ms)  
5. **Timeline / layers** — layer chips + selected timing inspector  
6. **Preview ↔ export geometry** — shared normalized coords + same font-size scaling helper; PNG layers at source resolution  
7. **FFmpeg rendering** — primary path is Flutter PNG → `overlay` with `enable='between(t,…)'` (reliable when `drawtext` is absent). Optional `drawTextFilter` helper kept for future probe use  
8. **Non-destructive** — new Photos asset; originals unchanged; trim/merge/record/privacy untouched  
9. **SE-friendly UI** — capped preview height, scrollable inspector, fixed export bar  
10. **Cancel / progress / errors** — AppBar cancel, progress text, empty/fail messages, max 24 overlays  

---

## Files added / modified

| File | Role |
|------|------|
| `lib/models/studio_annotation.dart` | **New** annotation model |
| `lib/services/studio_annotation_geometry.dart` | **New** clamp / timing / enable helpers |
| `lib/services/studio_annotation_renderer.dart` | **New** PNG renderer (preview-matched) |
| `lib/services/studio_annotation_filters.dart` | **New** FFmpeg filter_complex builder |
| `lib/services/video_studio_service.dart` | `exportAnnotatedClip` |
| `lib/screens/studio/video_annotate_studio_screen.dart` | **New** Annotate Studio UI |
| `lib/screens/videos/videos_screen.dart` | Clips → Annotate entry |
| `test/studio_annotation_test.dart` | **New** geometry/timing/filter tests |
| `docs/phase3b2_implementation_report.md` | This report |
| `docs/phase3b2_device_test_checklist.md` | Device QA (not executed) |

---

## Automated test results (executed)

| Check | Result |
|-------|--------|
| `flutter analyze lib test` | **No issues found** |
| `flutter test` | **20/20 passed** |
| Physical iPhone annotate/export | **Not executed** |

---

## Known limitations

1. Export always re-encodes (H.264/AAC); not stream-copy.  
2. Preview text uses `.SF UI Text`; export PNG uses the same family via `TextPainter` — still verify on device.  
3. Preview font size scales with **on-screen** video height; export uses **source** pixel height — proportions match; absolute pixel sizes differ by scale (intentional).  
4. No freehand pen tool; shapes are box/arrow/highlight only.  
5. Max 24 overlays per export.  
6. `drawtext` is not the primary path (PNG fallback is default for reliability).  
7. Bold/italic limited to weight toggle via defaults (w700); no custom TTF asset bundled yet.  

---

## Still requires physical iPhone testing

See [`phase3b2_device_test_checklist.md`](phase3b2_device_test_checklist.md). None marked passed:

- Text/shape export matches preview on portrait & landscape  
- Timing windows accurate  
- A/V sync after annotate export  
- Originals unchanged  
- Cancel / low storage / many overlays  
- iPhone SE layout (no overflow)  
- Regression: Record, privacy/OCR, trim (3A), merge (3B-1)  

---

## Gate for Phase 3B-3

Await review of 3B-2 before implementing Guided Zoom.
