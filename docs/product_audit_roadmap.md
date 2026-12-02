# SH Shield — Product Audit & Implementation Roadmap

**Date:** 2026-11-20  
**Scope:** Flutter app + iOS ReplayKit extensions  
**Product vision:** Recording-first professional iPhone screen recorder with Smart Video Studio + Smart Privacy Protection  
**Constraint:** No redesign or feature removal until this audit is approved

---

## Executive verdict

| Pillar | Status today |
|--------|----------------|
| **1. Professional Screen Recording** | **Strong pipeline** (broadcast + in-app → Photos). Quality presets are **UI-only**. No countdown. Mic is Apple-sheet / hardcoded. Encode is fixed **H.264 @ 6 Mbps @ native size**. |
| **2. Smart Video Studio** | **Not built.** FFmpeg is used only for privacy `boxblur` export. No trim, merge, zoom, annotations, or social export presets. |
| **3. Smart Privacy Protection** | **Mostly complete** (OCR emails/phones, Privacy Score, manual cover, safe export, share guard). Gaps: no OCR bounding boxes, static full-duration blur only, optional post-record review not yet a recording-first flow. |

The app is a solid **capture + redact** foundation. Becoming a **premium professional recorder** requires real native quality wiring, studio features on top of FFmpeg, and a recording-first IA — without inventing fake quality controls.

---

## 1. Features already fully implemented

### Recording
- Full-device **ReplayKit broadcast** via `RPSystemBroadcastPickerView` (`SceneDelegate` + `BroadcastUploadExtension`)
- **In-app** capture via `RPScreenRecorder` (app UI only)
- Mutual exclusion (broadcast vs in-app)
- `AVAssetWriter` MP4 encode in extension (`BroadcastVideoWriter`)
- App Group status sync + pending file path
- Auto-import to Photos on app resume / become active
- Live elapsed timer while recording
- Global recording indicator + stop-help dialog (correctly notes app cannot stop broadcast)
- Simulator detection / ReplayKit availability checks
- MethodChannel `azrecorder/replaykit` (picker, status, import, start/stop in-app, audio mode, debug)

### Privacy
- On-device OCR for **emails + phone-like strings** (5 sampled frames)
- **Privacy Score** = `100 - (findings × 12)`, clamped 0–100
- Manual cover regions (add / drag / delete) with live preview
- **Safe export** via FFmpeg static `boxblur` overlays → Photos
- **Share guard** (advisory: score, findings, Protect / Share anyway)
- Needs-review queue, status badges, Redact dashboard, Protect picker
- Clip state persistence (`PrivacyStorageService`)

### Library / tools
- Clips library (search, sort, play, share with guard)
- Video Info (metadata inspect)
- Theme light/dark, onboarding, settings / help links

---

## 2. Features only partially implemented

| Feature | What works | What’s missing |
|---------|------------|----------------|
| **Recording presets** (Support / Tutorial / Chats / General) | Chips + post-save hint text | No effect on bitrate, resolution, FPS, audio, or post-flow |
| **Microphone** | Broadcast: Apple sheet mic button; in-app: always on | No in-app mute/unmute; no clear “mic on/off confirmed” state for broadcast |
| **App / system audio** | Native can receive `.audioApp`; debug modes exist | Release forces **micOnly**; no mic+app mix; debug panel flagged off |
| **Pause** | Status text when system pauses broadcast | No in-app pause control (and broadcast pause is system-owned) |
| **OCR → cover** | Tap finding seeks to time + inserts cover | Uses **hardcoded bands**, not OCR boxes (“OCR has no boxes yet”) |
| **Blur editor** | Move + delete | No resize handles; regions are **full-duration** (no start/end time) |
| **Safe export path** | Works in-session | Path not persisted; reopen studio → “Share protected” may fall back to original |
| **Privacy Score after edit** | Score from scan | Not recomputed after covering / export |
| **Post-record privacy** | Share guard / Redact tab exist | Not offered as optional “Review after recording?” primary flow |
| **Recording management** | Clips tab + Photos import | No rename, favorites, folders, duration filters, or “session notes” |

---

## 3. Features technically possible on iOS

### Recording (ReplayKit / AVFoundation)
| Capability | Feasibility |
|------------|-------------|
| Reliable broadcast capture | Yes (already shipped) |
| Bitrate / codec / keyframe tuning in extension | Yes (`AVAssetWriter` settings) |
| Optional downscale (e.g. 1080p / 720p) | Yes (re-encode / scale); cannot exceed screen resolution |
| Target FPS by dropping frames | Partially (drop samples; cannot force higher than system delivers) |
| Mic via Apple broadcast sheet | Yes (required UX) |
| App audio in broadcast extension | Yes (buffers available; DRM may silence) |
| Mix mic + app into one track | Yes with native audio mixing work |
| Pre-start countdown UI | Yes (Flutter); does not change OS capture |
| In-app mic toggle | Yes (`isMicrophoneEnabled`) |
| HEVC encode option | Yes on supported devices |

### Video Studio (current stack: `ffmpeg_kit_flutter_new` + Flutter UI)
| Capability | Feasibility |
|------------|-------------|
| Trim | Yes (FFmpeg `-ss`/`-to` or trim filters) |
| Merge / concat | Yes (FFmpeg concat) |
| Crop / scale / aspect presets (9:16, 1:1, 16:9) | Yes |
| Zoom / Ken Burns-style zoompan | Yes (export); preview can be Flutter-only |
| Text burn-in | Possible (`drawtext` + bundled fonts, or Flutter overlay → re-encode) |
| Smart zoom (focus on UI region over time) | Possible as **guided** keyframes; true auto-UI tracking is hard/advanced |

### Privacy improvements
| Capability | Feasibility |
|------------|-------------|
| OCR bounding boxes → precise cover | Yes (ML Kit already returns geometry; unused today) |
| Timed blur regions | Yes (FFmpeg `enable='between(t,…)'`) |
| Denser frame sampling | Yes (performance tradeoff) |
| Face detection blur | Yes with extra ML Kit / Vision |
| Optional post-record review prompt | Yes (Flutter UX) |

---

## 4. Features requiring native Swift integration

| Feature | Why Swift / extension work is required |
|---------|----------------------------------------|
| Real **quality presets** (bitrate, scale, codec) | Encode lives in `BroadcastVideoWriter`; must read settings from App Group / setup before samples |
| **Frame pacing / FPS cap** | Must drop/select buffers in the extension writer |
| **Mic + app audio mix** | Extension audio pipeline (`BroadcastAudioTrack` / writer) |
| Expose mic state after Apple sheet | Limited; mostly user-driven. Can document + detect silence heuristics only |
| Custom in-app capture encode | Prefer `startCapture(handler:)` over opaque `startRecording` if custom encode needed |
| Camera PiP / watermark during capture | Separate capture + compositing in extension |
| Reliable stop of broadcast from app | **Impossible** — must stay user/system (status bar / Control Center) |
| Opening Photos | Already native (`azrecorder/photos`) |

Flutter alone can do: countdown UI, preset selection UI, post-save prompts, studio editing UI, FFmpeg export recipes, OCR box mapping.

---

## 5. Features not supported by iOS / ReplayKit

Do **not** ship or market these as working controls:

- Silent / background start of full-device recording without system UI  
- Programmatic stop of system broadcast from the containing app  
- Guaranteed capture of DRM / protected video (often black frames / silent audio)  
- Recording at resolution **above** the device screen  
- Guaranteed custom FPS higher than ReplayKit delivers  
- Full-device capture via in-app `RPScreenRecorder` alone  
- ReplayKit on Simulator  
- Stealth / undetectable recording  
- Unlimited memory-safe multi-hour sessions without extension constraints  

Any “quality” control must map to a real `AVAssetWriter` / FFmpeg parameter or be labeled as guidance only.

---

## Architecture snapshot (current)

```
RecordScreen
  ├─ Broadcast → showBroadcastPicker → BroadcastUploadExtension
  │     → BroadcastVideoWriter (H.264 6 Mbps, native size, micOnly in release)
  │     → App Group MP4 → import → Photos
  └─ In-app → RPScreenRecorder → Photos

PrivacyStudioScreen
  ├─ PrivacyScanService (ML Kit text, 5 frames, no boxes)
  ├─ BlurRegionOverlay (static normalized rects)
  └─ SafeExportService (FFmpeg boxblur only)

Clips / Video Info / Share guard
  └─ Library + advisory privacy check

Smart Video Studio
  └─ (absent)
```

---

## Implementation roadmap (prioritized)

Principles:
1. Recording remains the main identity.  
2. No fake quality knobs.  
3. Keep existing working capture + privacy; extend them.  
4. Studio builds on FFmpeg already in the project.  
5. Privacy stays powerful but optional after record.

### Phase 0 — Align identity (no feature deletion)
**Goal:** Recording-first IA and copy; privacy as differentiator.  
**Effort:** Medium · **Risk:** Low · **Native:** Minimal  

- Make Capture / New the home primary CTA and first tab emphasis  
- Optional “Review privacy after save?” sheet (skipable)  
- Update App Store / in-app copy: professional recorder + privacy + studio roadmap  
- Keep Redact / Cover Info intact  
- **Do not** remove OCR, score, share guard, or broadcast pipeline  

**Exit criteria:** First open clearly feels like a recorder; privacy is one tap away, not the sole story.

---

### Phase 1 — Make recording professionally real
**Goal:** Presets and guidance that actually affect capture or honest UX.  
**Effort:** High · **Risk:** Medium · **Native:** Required for quality  

| Priority | Item | Notes |
|----------|------|-------|
| P0 | Wire presets → App Group encode settings | e.g. High 8–10 Mbps / Standard 6 Mbps / Efficient 3–4 Mbps + optional max dimension |
| P0 | 3–2–1 countdown before opening picker | Flutter-only; then existing broadcast flow |
| P0 | Clear mic guidance + post-capture audio checklist | Don’t claim in-app mic toggle for broadcast |
| P1 | In-app mic toggle for in-app mode only | Native `isMicrophoneEnabled` |
| P1 | Recording session summary after import | Duration, preset, “Open in Studio / Privacy / Clips” |
| P1 | HEVC option (device-capable) | Native writer; fallback H.264 |
| P2 | Optional FPS cap (30) via frame drop | Native; label honestly |
| P2 | Experimental mic+app mix (behind quality gate) | Native; test DRM cases |

**Exit criteria:** Choosing High vs Efficient changes file bitrate/size on device; countdown ships; no fake “4K” claims.

---

### Phase 2 — Smart Privacy upgrade (differentiator)
**Goal:** Best-in-class redact for a recorder, still optional.  
**Effort:** Medium · **Risk:** Low–Medium · **Native:** None / little  

| Priority | Item | Notes |
|----------|------|-------|
| P0 | Use ML Kit bounding boxes for email/phone | Precise auto-cover |
| P0 | Optional post-record privacy prompt | Never mandatory |
| P1 | Resize handles for cover regions | Flutter UI |
| P1 | Timed cover regions + FFmpeg `enable` | Matches tutorial use cases |
| P1 | Persist last safe-export asset id/path | Reliable “Share protected” |
| P2 | Denser sampling / progress UI | Balance battery |
| P2 | Face-detection cover (opt-in) | New ML Kit dep |

**Exit criteria:** Tap finding places cover on actual text; user can skip privacy forever and still record/export.

---

### Phase 3 — Smart Video Studio (MVP)
**Goal:** Real editing value beyond privacy blur.  
**Effort:** High · **Risk:** Medium · **Native:** Mostly FFmpeg + Flutter  

| Priority | Item | Notes |
|----------|------|-------|
| P0 | Trim UI (in/out) + FFmpeg export | Core studio |
| P0 | Social export presets | 9:16 / 1:1 / 16:9 via scale+pad/crop |
| P1 | Merge 2+ clips | Multi-select + concat |
| P1 | Text annotations (burn-in) | Bundled font; keep simple styles |
| P2 | Guided Smart Zoom | User sets focus points / keyframes → zoompan |
| P2 | Studio home entry from post-record sheet | Recording → Studio path |

**Exit criteria:** User can record → trim → export vertical social cut without leaving the app. No timeline NLE required for v1.

---

### Phase 4 — Premium polish & management
**Goal:** Feel professional, not template-recorder.  
**Effort:** Medium · **Risk:** Low  

- Clip organization (favorites, tags: Bug / Tutorial / Personal)  
- Export recipes tied to presets (Support → privacy suggest; Tutorial → trim+zoom suggest)  
- Distinctive typography / iconography (recording + studio metaphor; orange accent retained)  
- Reliability: import edge cases, long recordings, memory  
- App Store screenshots: Record → Studio → Privacy (in that order)  

---

## Suggested build order (next engineering sprints)

1. **Audit sign-off** (this document)  
2. **Phase 0** recording-first shell (IA + optional privacy prompt) — no fake controls  
3. **Phase 1 P0** native quality presets + countdown + honest mic UX  
4. **Phase 2 P0** OCR bounding boxes  
5. **Phase 3 P0** trim + social export presets  
6. Then deepen audio mix, timed blur, merge, annotations, smart zoom  

---

## Explicit non-goals (near term)

- Android / desktop  
- Ads / IAP scaffolding (unless you request monetization later)  
- Fake “Ultra HD / 120fps” toggles  
- Mandatory privacy before share  
- Removing working ReplayKit or OCR flows  
- Full desktop-class NLE in v1  

---

## Decision needed from you before implementation

1. Confirm this roadmap order (Phase 0 → 1 → 2 → 3).  
2. For **quality presets**, pick an honest set, e.g.:
   - **High** — native resolution, ~8–10 Mbps H.264/HEVC  
   - **Standard** — native, ~6 Mbps (current)  
   - **Efficient** — max 1080p or 720p, ~3–4 Mbps  
3. For Studio MVP: **trim + social presets** first, or **trim + text** first?  
4. Should post-record privacy be a **soft prompt once**, or a **settings toggle** defaulting to off/on?

No redesign or removals will start until you approve the above.
