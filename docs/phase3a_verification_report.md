# Phase 3A — Final Technical Verification Report

**Date:** 2026-11-20  
**Scope:** Code review + automated checks only  
**Physical iPhone testing:** Not executed — items below remain **unvalidated on device**  
**Phase 3B:** Not implemented (plan only)

---

## Executive verdict

Phase 3A Studio MVP is **architecturally consistent** with the product goals (non-destructive edit, Fit/Fill presets, Clips entry, recording-first IA). Static review and unit tests support the intended FFmpeg filter behavior.

**Not fully validated** until physical iPhone QA confirms trim accuracy, A/V sync, real export metrics, cancel/disk behavior, and regression of recording / OCR / privacy / safe export.

---

## Automated checks (executed)

| Check | Result |
|-------|--------|
| `flutter analyze lib test` | **No issues found** |
| `flutter test test/studio_export_options_test.dart` | **8/8 passed** |
| Physical device / ReplayKit / Photos export runs | **Not executed** |
| Instrument-measured bitrate / duration of exported MP4s | **Not executed** |

Unit coverage added for pure Studio geometry (`StudioVideoFilters` + trim duration / bitrate ordering). FFmpeg execution itself is not unit-tested in this environment (requires native kit + real media).

**Files touched for verifiability (no product feature change):**
- `lib/services/studio_video_filters.dart` — extracted pure filter/size helpers  
- `test/studio_export_options_test.dart` — automated assertions  
- `lib/services/video_studio_service.dart` — delegates to helpers  

---

## Requirement-by-requirement review

### 1. Trimming — start/end timestamps

| Aspect | Code review finding | Device status |
|--------|---------------------|---------------|
| UI selection | `RangeSlider` maps fractions → `_start` / `_end` Durations; selected duration displayed | Needs device |
| FFmpeg | `-ss {start} -i … -t {duration}` with ms→sec `toStringAsFixed(3)` | Needs device |
| Min length | Rejects `< 200 ms` | Logic OK; needs device UX |
| Accuracy | **Input seek** (`-ss` before `-i`) is faster but can land near keyframes (~±0.1–1s typical). Frame-accurate would use `-ss` after `-i` (slower). | **Must measure on device** |

**Verdict:** Logic is sound; **timestamp accuracy is not claimed verified** without device measurement against known markers.

### 2. Audio/video synchronization after trim

| Aspect | Finding | Device status |
|--------|---------|---------------|
| Encode | Video `libx264` + audio `aac` from same seeked input | Needs device |
| Intent | Shared `-ss`/`-t` keeps A/V cut points aligned relative to each other | Code OK |
| Risk | Keyframe seek + re-encode can introduce short lead-in/out skew on some recordings | **Must listen + scrub on device** |

**Verdict:** Design favors sync; **not device-validated**.

### 3. Original / 9:16 / 16:9 / 1:1 configurations

| Preset | Automated | Code |
|--------|-----------|------|
| Original | Pass — even `scale=W:H`, no crop/pad | OK |
| 9:16 | Pass — target ratio ≈ 9/16, even dims | OK |
| 16:9 | Pass — long edge ≤ 1920 | OK |
| 1:1 | Pass — square even size | OK |

**Device still required:** play each export in Photos; confirm orientation and social-app framing.

### 4. Fit never unintentionally crops

| Layer | Finding |
|-------|---------|
| FFmpeg | Fit = `force_original_aspect_ratio=decrease` + `pad=…:black` — **no `crop=`** (unit-tested) |
| Preview | `BoxFit.contain` inside target `AspectRatio` |

**Verdict:** Filter contract is correct in code/tests. **Visual confirmation on device still required** (especially landscape → 9:16 Fit).

### 5. Fill preview of cropped areas

| Layer | Finding |
|-------|---------|
| Preview | `BoxFit.cover` inside target aspect — edges clipped in UI |
| FFmpeg | `increase` + `crop=` — center crop (unit-tested) |
| Gap | Preview does not draw an explicit “crop mask” overlay beyond cover clipping; Fill subtitle warns of edge crop |

**Verdict:** Preview model matches Fill semantics. Optional UX improvement (dimmed crop zones) deferred — not a blocker for 3A review.

### 6. Output resolution, bitrate, file size, duration

| Property | How set in code | Automated | Device |
|----------|-----------------|-----------|--------|
| Resolution | Derived from source long edge + preset; max edge 1920; even dims | Geometry unit-tested | Measure with Photos / ffprobe |
| Video bitrate | High 8M / Standard 4.5M / Efficient 2.5M (`-b:v`) | Ordering unit-tested | Confirm file size trend |
| Audio bitrate | 192k / 128k / 96k | Ordering unit-tested | Confirm presence |
| Duration | `-t` from selection | Logic only | Compare ± tolerance |
| File size | Emergent from encode | Not predicted | Compare High > Efficient |

**No proactive free-space probe** before encode; empty/tiny output → user-facing error.

### 7. Original recordings unchanged

| Path | Finding |
|------|---------|
| Export | Writes `studio_*.mp4` under temp dir; saves **new** Photos asset |
| Source | Input path used read-only (`-i`); never overwritten |
| UI | Completion copy states original unchanged |

**Verdict:** Non-destructive by design. **Confirm on device** that the source Photos asset duration/size is unchanged after export.

### 8. Cancellation, failures, low disk, large files

| Scenario | Code behavior | Device status |
|----------|---------------|---------------|
| Cancel | AppBar Cancel → `FFmpegKit.cancel`; cancelled result + temp delete | Needs device mid-export |
| FFmpeg fail | Generic error; temp deleted | Needs device |
| Empty/tiny output | Treated as storage/export failure | Needs low-storage test |
| Photos save fail | `success` with file + warning if Photos fails | Needs permission edge case |
| Large clips | Full re-encode of selection; memory managed by FFmpeg kit | Needs multi-minute stress |
| Disk | No `statfs` preflight | Needs low-disk test |

**Verdict:** Paths exist; **none of these failure modes were executed here**.

### 9. App Group cleanup vs pending recordings

**Reviewed:** `BroadcastVideoWriter.cleanupOldRecordings`

- Keeps newest 8 MP4s; deletes older.
- **Skips** path matching `replaykit_last_saved_path` while status ∈ `{saved_to_container, saving, requested}`.
- Import (`SceneDelegate.importPendingBroadcastVideoIfNeeded`) deletes App Group file **only after successful Photos save**; on Photos error, file + status remain for retry.

**Residual risk (code-level, not observed):** path string equality (`stale.path == pendingPath`) must match filesystem normalization; status stuck outside the protect set could leave a pending file unprotected on next cleanup. Worth watching in multi-recording device sessions.

**Device status:** Not executed — checklist item remains open.

### 10. Recording, OCR, privacy, safe-sharing still functional

| Area | Static review | Device |
|------|---------------|--------|
| Record tab / presets / mic / broadcast | Still present; Record remains default shell tab | Needs regression |
| OCR + covers | Entire-clip default; timed ~3s opt-in with warning | Needs regression |
| Safe export | Existing `SafeExportService` boxblur + optional timed `enable=` | Needs regression |
| Clips Edit in Studio | Entry preserved; does not remove Cover/share flows | Needs regression |

**Studio does not modify privacy export pipelines.** No evidence of feature removal from static review. **Functional regression not claimed passed.**

---

## Known technical limitations (Phase 3A)

1. Trim uses **input seeking** — not guaranteed frame-accurate.  
2. Always **re-encodes** (H.264/AAC); not stream-copy; quality/size differ from source.  
3. Max output long edge **1920**.  
4. Trim UI is `RangeSlider`, not a filmstrip/thumbnail timeline.  
5. Preview play does not hard-loop within trim bounds (seeks when scrubbing outside).  
6. No disk-space preflight API.  
7. FFmpeg kit App Store license/flavor remains a **distribution compliance** item (pre-existing dependency).  
8. Fill preview shows crop via `BoxFit.cover` without a dedicated crop-hud overlay.

---

## Physical iPhone testing still required

Do **not** treat any of the following as passed:

- [ ] Trim start/end vs known on-screen timestamps (± tolerance documented)  
- [ ] A/V sync after trim (mic + screen content)  
- [ ] Original / 9:16 / 16:9 / 1:1 exports in Photos  
- [ ] Fit: no content loss vs Fill: expected edge crop  
- [ ] Measured resolution, approx bitrate/size, duration  
- [ ] Original asset unchanged after export  
- [ ] Cancel mid-export; fail paths; low storage; long recording  
- [ ] Multiple broadcasts → pending import never lost to cleanup  
- [ ] Record + OCR cover (entire vs timed) + safe export share still work  

Use: [`docs/phase3a_device_test_checklist.md`](phase3a_device_test_checklist.md)

---

## Gate for Phase 3B

**Recommendation:** Proceed to **implement** Phase 3B only after the device checklist above is completed (or explicitly waived by product owner with known risk). Architecture plan for 3B is ready in [`docs/phase3b_implementation_plan.md`](phase3b_implementation_plan.md).
