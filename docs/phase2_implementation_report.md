# Recording Reliability Review + Phase 2 Implementation Report

**Date:** 2026-11-20  
**Scope:** Step 1 recording pipeline review/fixes · Step 2 Smart Privacy improvements  
**Phase 3:** Not started

---

## Step 1 — Recording verification (dev environment)

### Issues found and fixed

| Issue | Impact | Fix |
|-------|--------|-----|
| Writer waited for audio before `startWriting` | Mic-off sessions queued then **dropped** frames after pending cap | Soft 0.4s / 24-frame deadline; start video-only if no audio; audio still added **before** start when mic arrives in time |
| Finalize timeout 12s | Risk of timeout on longer/High encodes | Raised to **45s** in `SampleHandler` |
| Quality report used configured size/bitrate | Could misrepresent Efficient scaling / actual rate | Read `naturalSize` from file; prefer track `estimatedDataRate` or `fileSize×8/duration`; store **requestedBitrate** separately |
| HEVC add failure | Could fail High preset hard | Second-chance **H.264 fallback** if HEVC input cannot be added |
| App Group recordings accumulate | Disk growth | Cleanup keeps newest **8** MP4s on prepare |
| Pending buffer retention | Memory pressure | Cap 45; clear after flush/finish |

### Checks possible without a physical iPhone

| Check | Result |
|-------|--------|
| `flutter analyze lib` | **No issues found** |
| Code review: preset → App Group → writer settings | Wired (`setBroadcastQualityPreset` + `BroadcastQualitySettings.currentPreset`) |
| Code review: report fields include measured + requested bitrate | Implemented |
| Actual encode / HEVC / A-V sync / Photos playback | **Not verified** — needs device (see checklist) |

### Physical device checklist

See [`docs/recording_device_test_checklist.md`](recording_device_test_checklist.md).  
**Do not treat any device row as passed unless executed on hardware.**

---

## Step 2 — Smart Privacy Improvements

### Implemented

1. **OCR bounding boxes**  
   - Scan walks ML Kit blocks/lines/elements  
   - Normalized boxes stored on `PrivacyFinding`  
   - Tap finding places cover on box (padded); fallback band only if no geometry  

2. **Time-based covers**  
   - `BlurRegion` supports `startTimeFraction` / `endTimeFraction`  
   - OCR placements get ~±1.5s window around sample time  
   - Manual tap covers remain full-duration  
   - Preview dims inactive timed regions; clock badge on timed covers  
   - FFmpeg `overlay=…:enable='between(t,…)'` for timed bake-in  

3. **Improved email/phone detection**  
   - Stricter email pattern + validation  
   - Phone requires 10–15 digits, rejects repeated/000 patterns  
   - Denser frame sampling (7 points)  
   - Dedupe prefers entries that have boxes  

4. **Optional post-recording privacy review**  
   - Already present from Phase 1 (session summary + Settings toggle)  
   - Preserved; still never blocks clip access  

5. **Reliable safe export**  
   - Timed + full-duration regions in one filter chain  
   - `faststart` movflag  
   - Persist `lastSafeExportPath` on `PrivacyVideoState` and restore file if still on disk  
   - Share protected prefers restored export path  

### Modified / added files

**Recording reliability**
- `ios/BroadcastUploadExtension/BroadcastVideoWriter.swift`
- `ios/BroadcastUploadExtension/BroadcastQualitySettings.swift`
- `ios/BroadcastUploadExtension/SampleHandler.swift`
- `ios/Runner/BroadcastQualityReader.swift`
- `lib/models/recording_quality_report.dart`
- `docs/recording_device_test_checklist.md`

**Phase 2 privacy**
- `lib/models/blur_region.dart`
- `lib/models/privacy_scan_result.dart`
- `lib/models/privacy_video_state.dart`
- `lib/services/privacy_scan_service.dart`
- `lib/services/safe_export_service.dart`
- `lib/screens/privacy/privacy_studio_screen.dart`
- `lib/widgets/blur_region_overlay.dart`
- `docs/phase2_implementation_report.md` (this file)

### Preserved
- Recording presets, countdown, session summary, ReplayKit broadcast/in-app  
- Share guard, library, Redact dashboard  
- No Phase 3 studio (trim/merge/annotations)  
- No full UI redesign  

---

## Tests performed

| Test | Result |
|------|--------|
| `flutter analyze lib` | Pass — no issues |
| Physical iPhone recording matrix | **Not run** |
| Physical OCR box accuracy / timed export visual check | **Not run** — requires device + clips with on-screen emails/phones |

---

## Limitations / remaining device verification

1. OCR boxes are as accurate as ML Kit + thumbnail sampling; brief on-screen text can still be missed.  
2. Timed windows are approximate (±1.5s around sample), not continuous tracking of moving text.  
3. Manual cover resize handles still not implemented (drag + delete only).  
4. Safe export path may vanish after OS temp cleanup; Photos copy remains the durable artifact.  
5. FFmpeg timed `enable` expressions must be validated on device with a known timed region.  
6. Recording A/V sync and Efficient downscale quality need the physical checklist.  

---

## Next (not started)

- Phase 3 Smart Video Studio MVP (trim + social export presets)  
- Optional: cover resize handles, denser OCR, face blur  
