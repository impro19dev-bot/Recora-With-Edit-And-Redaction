# Phase 3A — Video Studio MVP Implementation Report

**Date:** 2026-11-20  
**Scope:** Trim + social aspect export + Clips “Edit in Studio”  
**Phase 3B:** Not started

---

## Pre-implementation audits

### App Group recording cleanup
**Risk found:** `cleanupOldRecordings(keepingNewest: 8)` could delete a file still referenced by `replaykit_last_saved_path` while status is `saved_to_container` / `saving` / `requested`.

**Fix:** Skip deletion of the pending import path while those statuses are active  
(`BroadcastVideoWriter.cleanupOldRecordings`).

Import still deletes the App Group file **only after** a successful Photos save.

### Timed privacy covers
**Risk found:** Auto ±1.5s timed covers from OCR could re-expose text that remains on screen longer.

**Fix:** OCR “tap to cover” now asks:
- **Entire clip (recommended)** — default safer path  
- **This moment only** — opt-in timed ~3s window with explicit warning  

---

## Feature summary (Phase 3A)

### 1. Video trimming
- Interactive `RangeSlider` start/end handles  
- Live duration display  
- Preview seeks to selection  
- Source file never overwritten  
- Export writes a **new** MP4 (optional Photos save)

### 2. Social export presets
| Preset | Behavior |
|--------|----------|
| Original | Keep source aspect |
| 9:16 | Vertical |
| 16:9 | Landscape |
| 1:1 | Square |
| **Fit** | Scale + black pad — **no crop** |
| **Fill** | Scale + center crop (may crop edges) |
| Quality High / Standard / Efficient | Real H.264/AAC bitrates |

### 3. Studio integration
- Clips sheet → **Edit in Studio**  
- Works on recorded and Photos-imported clips  
- Orange-accent UI consistent with app  
- Recording remains primary (Record tab unchanged as default)

---

## Modified / added files

| File | Role |
|------|------|
| `ios/BroadcastUploadExtension/BroadcastVideoWriter.swift` | Protect pending import during cleanup |
| `lib/screens/privacy/privacy_studio_screen.dart` | Safer OCR cover timing choice |
| `lib/models/studio_export_options.dart` | **New** aspect / fit / quality models |
| `lib/services/video_studio_service.dart` | **New** FFmpeg trim + aspect export |
| `lib/screens/studio/video_studio_screen.dart` | **New** Studio UI |
| `lib/screens/videos/videos_screen.dart` | Edit action |
| `lib/screens/home/home_screen.dart` | Clips copy mentions Studio |
| `docs/phase3a_implementation_report.md` | This report |
| `docs/phase3a_device_test_checklist.md` | Device QA |

---

## FFmpeg / App Store notes
- Reuses existing `ffmpeg_kit_flutter_new` (already used for privacy safe export).  
- Studio export uses `libx264` + `aac` re-encode for accurate trim/aspect.  
- No new native dependencies added.  
- Confirm your FFmpeg kit package license/compliance for App Store (GPL vs LGPL build flavor) matches your distribution plan — this project already depended on the same package before Phase 3A.

---

## Automated verification

| Check | Result |
|-------|--------|
| `flutter analyze lib` | **No issues found** |
| Physical iPhone trim/export/A-V sync | **Not performed** |

---

## Physical device checklist

See [`docs/phase3a_device_test_checklist.md`](phase3a_device_test_checklist.md).

---

## Known limitations
1. Trim UI is a range slider (not a frame-accurate filmstrip scrubber).  
2. Export re-encodes (not stream-copy) — slower but accurate.  
3. Cancel relies on FFmpegKit cancel; very short races may still finish.  
4. Fill mode intentionally crops; Fit never crops.  
5. Output long-edge capped at 1920; never upscales beyond source long edge intent.  
6. Phase 3B (merge / text / guided zoom) not implemented.

---

## Not started
- Phase 3B advanced editing  
- Full NLE timeline / multi-track  
