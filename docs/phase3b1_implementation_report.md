# Phase 3B-1 — Video Merge & Reordering Implementation Report

**Date:** 2026-11-20  
**Scope:** Multi-clip merge, drag reorder, normalize, non-destructive export  
**Phase 3B-2 / 3B-3:** Not started  
**Physical iPhone testing:** **Not executed** (explicitly not claimed passed)

### Verification policy note
Phase 3A physical-device gate was **waived only as a prerequisite to start 3B development**. Unverified 3A and 3B-1 behaviors remain documented. Physical testing is still required before App Store release.

---

## Features implemented

1. **Multi-select from library** — Clips header **Merge** and clip sheet **Merge clips**; picker adds additional library videos.  
2. **Drag-and-drop reorder** — `ReorderableListView` with drag handles; order = export order.  
3. **Thumbnails + durations** — Per-clip thumb, title, resolution, duration; timeline total duration.  
4. **Normalize incompatible formats** — Each clip Fit-padded into a shared canvas (first-clip aspect, long edge ≤ 1920, 30 fps, yuv420p, H.264/AAC). Silent-audio fallback when a clip has no audio track.  
5. **A/V sync intent** — Per-clip normalize keeps audio mapped with video; concat after identical params.  
6. **Single merged export** — Concat demuxer (`-c copy`, re-encode fallback) → new Photos asset.  
7. **Originals unchanged** — Sources read-only; new `Merged Clip` only.  
8. **Cancel / errors / empty output** — Cancel in AppBar; progress text; empty-file / normalize / merge failure messages.  
9. **SE-friendly layout** — Scrollable body + fixed export bar; no intentional overflow hacks.

---

## Files modified / added

| File | Change |
|------|--------|
| `lib/models/studio_merge_clip.dart` | **New** timeline clip + source models |
| `lib/services/studio_merge_filters.dart` | **New** canvas / normalize VF / concat list helpers |
| `lib/services/video_studio_service.dart` | `exportMergedClips` + shared `_run` / `_finishOutput` |
| `lib/screens/studio/video_merge_studio_screen.dart` | **New** Merge Studio UI |
| `lib/screens/videos/videos_screen.dart` | Merge entry points |
| `test/studio_merge_filters_test.dart` | **New** unit tests |
| `docs/phase3b1_implementation_report.md` | This report |
| `docs/phase3b1_device_test_checklist.md` | Device QA (not executed) |

---

## Automated test results

| Check | Result |
|-------|--------|
| `flutter analyze lib test` | **No issues found** |
| `flutter test` | **13/13 passed** (8 Phase 3A + 5 Phase 3B-1) |
| Physical device merge / A/V / Photos | **Not executed** |

---

## Known limitations

1. Canvas aspect follows the **first timeline clip** (reorder can change canvas). Clips Fit-padded (letterbox/pillarbox), not Fill-cropped.  
2. Forced **30 fps** on normalized segments — source fps may differ.  
3. Full re-encode per clip (CPU/time/storage); large merges need free disk for intermediates.  
4. No filmstrip preview of the concatenated result before export.  
5. Duplicate assets in timeline not supported (same id skipped when adding).  
6. FFmpeg concat stream-copy may fall back to re-encode.  
7. **No physical-device validation** of sync, duration sum, or memory on long jobs.

---

## Remaining physical-device test requirements

See [`phase3b1_device_test_checklist.md`](phase3b1_device_test_checklist.md). None of these are passed:

- Merge 2+ ReplayKit clips (with/without mic)  
- Reorder changes export order  
- Mixed portrait/landscape Fit pads correctly  
- Duration ≈ sum of clips; A/V in sync  
- Originals unchanged in Photos  
- Cancel mid-normalize / mid-merge  
- Low storage / long clips  
- iPhone SE layout (no overflow)  
- Regression: Record, OCR/privacy, 3A trim Studio  

---

## Gate for Phase 3B-2

Await product review of 3B-1 before implementing text overlays / annotations.
