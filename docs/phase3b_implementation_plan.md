# Phase 3B — Technical Implementation Plan

**Status:** 3B-1, 3B-2, and 3B-3 implemented (pending 3B-3 review). Phase 4 not started.  
**Device policy:** 3A physical gate waived only to start 3B; App Store release still requires device QA.  
**Product constraints:** Preserve Flutter project, recording-first IA, OCR/privacy/safe-export, orange Studio language

---

## Goals

Extend Video Studio beyond trim/aspect with:

1. **Merge** multiple clips with reorder  
2. **Text overlays** and timed annotations  
3. **Guided Zoom** with smooth keyframe animation  
4. Extra export options where FFmpeg/iOS already support them  

All exports remain **non-destructive** (new files only).

---

## Shared architecture (all 3B features)

```
Clips / Studio
    │
    ▼
StudioProjectModel          ← timeline clips, overlays, zoom keyframes
    │
    ▼
VideoStudioComposer         ← builds FFmpeg filter_complex / concat
    │
    ▼
VideoStudioService.export   ← existing cancel / temp / Photos save
```

### Recommended models

| Model | Responsibility |
|-------|----------------|
| `StudioTimelineClip` | Source asset/file ref, in/out trim, order index |
| `StudioTextOverlay` | Text, font style, color, position (normalized), start/end |
| `StudioZoomKeyframe` | Time, center (nx,ny), scale, easing |
| `StudioProject` | Ordered clips + overlays + zoom track + export options |

### Reuse

- Existing `ffmpeg_kit_flutter_new` pipeline (privacy + 3A Studio)  
- Existing cancel / temp cleanup / Photos save patterns  
- Orange Studio UI patterns from Phase 3A  

### Avoid

- Overwriting originals  
- Loading full multi-minute frames into Dart memory  
- Blocking Record tab or changing default shell tab  

---

## 1. Video merging with clip reordering

### User experience
- Add clips from Photos / current library  
- Drag-reorder timeline strip  
- Optional per-clip trim (reuse 3A range)  
- Export single concatenated MP4  

### Architecture
1. Resolve each `AssetEntity` → temp/local `File`  
2. Normalize each clip to a **common intermediate** (same resolution, fps, pixel format, audio layout) via FFmpeg  
3. Write `concat.txt` or use `concat` demuxer / `filter_complex concat=n=N:v=1:a=1`  
4. Final encode with selected quality preset  

**Why normalize first:** Mixed ReplayKit resolutions / HEVC vs H.264 / missing audio tracks break naive concat.

### Dependencies
- **Existing:** `ffmpeg_kit_flutter_new`, `photo_manager`, `path_provider`  
- **Likely new UI:** `ReorderableListView` / custom timeline (Flutter SDK)  
- **Optional:** no new native pods if FFmpeg concat is sufficient  

### Performance expectations
| Scenario | Expectation |
|----------|-------------|
| 2–3 short clips (<1 min each) | Tens of seconds on modern iPhone |
| Many clips / long total | Linear in total duration × re-encode cost |
| Memory | Stream via FFmpeg; avoid decoding all clips in Dart |

### iOS limitations
- Photos file access can be slow / iCloud placeholders — must ensure local file before FFmpeg  
- Extension memory limits do **not** apply (runs in app process), but large jobs can still OOM if filters are naïve  
- Backgrounding mid-merge may suspend FFmpeg — show foreground-only progress + cancel  
- Audio: clips without mic need `anullsrc` or silent AAC so concat audio graph stays valid  

### Failure / cancel
- Cancel active session (reuse `VideoStudioService.cancelExport`)  
- Delete intermediate segment files on cancel/fail  
- Surface “free storage” when intermediate + output cannot be written  

---

## 2. Text overlays and timed annotations

### User experience
- Add text on preview  
- Drag position; style (size, weight, color, optional background pill)  
- Set in/out times on the timeline  
- Optional “annotation” mode: arrow/box drawn as SVG-like overlay (phase: text first, shapes optional follow-up)

### Architecture
Prefer **FFmpeg `drawtext` / `drawbox`** burned into export (matches privacy “pixels changed” mental model):

```
[0:v]drawtext=text='…':x=…:y=…:enable='between(t,start,end)':fontsize=…:fontcolor=…[v]
```

Preview in Flutter with positioned `Text` widgets synced to `VideoPlayerController` time (WYSIWYG approximation).

### Dependencies
| Option | Pros | Cons |
|--------|------|------|
| **A. FFmpeg drawtext** (preferred if kit includes libfreetype) | Single export path | Font path on iOS; some FFmpeg kit builds omit drawtext |
| **B. Flutter overlay → image sequence / PNG + overlay filter** | Full font control via Flutter | Heavier; more I/O |
| **C. AVFoundation native composition** | Excellent fonts | New platform channel; diverges from current FFmpeg stack |

**Plan default:** Probe `drawtext` availability at runtime; if missing, fall back to **B** (render text to transparent PNG per overlay, `overlay=x:y:enable='between(t,…)'`).

### Performance
- Few overlays: negligible vs re-encode  
- Many timed overlays: filter_complex length grows; keep ≤ ~20 overlays for MVP  
- Preview: only paint overlays whose time window contains current position  

### iOS limitations
- Bundled fonts: ship a `.ttf` in app assets and pass `fontfile=` to FFmpeg  
- Emoji / RTL may render differently in FFmpeg vs Flutter preview  
- Safe area: UI positions are normalized 0–1 relative to video frame, not phone chrome  

---

## 3. Smooth Guided Zoom with keyframes

### User experience
- Place keyframes on timeline: time + focus point + zoom scale  
- Preview animates pan/zoom while playing  
- Export applies continuous transform between keyframes  

### Architecture
Interpolate in **filter time domain**:

1. Store keyframes sorted by `t`  
2. Generate either:  
   - **Segmented zoompan / crop+scale chain** between consecutive keyframes, or  
   - Expression-based `crop`/`scale` with `lerp` approximations piecewise  

Practical MVP approach:

```
For each keyframe pair (A → B):
  crop window size = source / scale(t)
  crop center lerps from A.center → B.center
  scale back to output size
```

Implement as a Dart builder that emits time-windowed FFmpeg filters (`enable='between(t,t0,t1)'`) or a single `zoompan` when motion is simple.

### Dependencies
- Existing FFmpeg  
- Preview: `Transform` + `FittedBox` driven by the same interpolation function used for export (shared Dart math = sync)  

### Performance
| Item | Note |
|------|------|
| Preview | Cheap (matrix transform on player) |
| Export | Re-encode required; zoompan can be CPU-heavy |
| Keyframe count | Start with ≤ 8 keyframes for MVP |

### iOS limitations
- Extreme zoom reveals compression blocks from screen recordings — cap max scale (e.g. 3×)  
- Must keep even crop dimensions for H.264  
- Audio unchanged (map audio through) to preserve sync  
- Simulator is insufficient for performance claims  

### Sync with trim
Zoom keyframe times are relative to the **edited timeline** (after trim/merge), not raw source file times.

---

## 4. Additional export options (where supported)

| Option | Feasibility | Notes |
|--------|-------------|-------|
| Mute audio | Easy | `-an` or drop audio map |
| GIF / short clip | Medium | Palettegen; length/resolution limits |
| HEVC output | Medium | Device/decoder support; App Store sharing quirks |
| Constant frame rate | Easy | `-r` / fps filter |
| Progress % | Medium | Parse FFmpeg logs / `statistics` callback |

Defer anything that requires new GPL-sensitive kit flavors without a compliance review.

---

## Suggested implementation order (after 3A device gate)

1. **StudioProject model + timeline UI shell** (empty merge list)  
2. **Merge + reorder** (hardest graph; unlocks multi-clip zoom/text)  
3. **Text overlays** (high user value; validate font path)  
4. **Guided Zoom keyframes** (shared interpolator for preview/export)  
5. Mute / progress polish  

Each step: unit tests for filter builders + device checklist + no Record/privacy regressions.

---

## Testing plan (Phase 3B — future)

### Automated
- Concat filter / file list builder  
- Overlay enable windows  
- Zoom lerp at sample times (preview == export math)  

### Physical iPhone (required before “done”)
- Merge 2–4 ReplayKit clips with/without mic  
- Reorder changes export order  
- Text readable on 9:16 Fit export  
- Zoom smooth, no A/V drift  
- Cancel mid-merge  

---

## Risk register

| Risk | Mitigation |
|------|------------|
| FFmpeg kit lacks `drawtext` | PNG overlay fallback |
| Concat audio mismatch | Normalize / silent track |
| Long exports + background | Foreground banner; cancel |
| Scope creep into full NLE | Cap keyframes/overlays; keep Record primary |
| App Store FFmpeg licensing | Stay on existing kit; no new binary without review |

---

## Explicit non-goals for first 3B slice

- Multi-track freeform audio editing  
- Transitions library (crossfade optional later)  
- Cloud render  
- Android  
- Claiming device performance numbers without measurement  
