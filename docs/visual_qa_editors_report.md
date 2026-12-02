# Visual QA Report — Video Editors

**Date:** 2026-11-20  
**Method:** Debug-only entrypoint `lib/visual_qa_editors_main.dart` + host `simctl` screenshots. Local MP4s injected into app Documents (not Photos permission bypass in production). Portrait sample letterboxed upright via FFmpeg inside the debug harness only.

**Devices:**
- iPhone SE (3rd gen) → `docs/visual_qa_screenshots/se_editors/`
- iPhone 15 → `docs/visual_qa_screenshots/ip15_editors/`
- iPhone 16 Pro Max → `docs/visual_qa_screenshots/ip16pm_editors/`

Production `lib/main.dart` is unchanged as the App Store entrypoint. Release builds must not target the QA harness.

---

## Screenshots (actual simulator)

| Screen | SE | iPhone 15 | 16 Pro Max |
|--------|----|-----------|------------|
| Trim portrait | `10_trim_portrait.png` | yes | yes |
| Trim landscape | `11_trim_landscape.png` | yes | yes |
| Merge (2 clips) | `12_merge_multi.png` | yes | yes |
| Annotate portrait | `13_annotate_portrait.png` | yes | yes |
| Annotate landscape | `14_annotate_landscape.png` | yes | yes |
| Guided Zoom portrait | `15_zoom_portrait.png` | yes | yes |
| Guided Zoom landscape | `16_zoom_landscape.png` | yes | yes |

---

## Issues found

1. **SE / short phones:** Editor control panels (QUALITY helper, SELECTED inspector) sat flush against the sticky Export bar and looked clipped without scrolling.
2. **Annotate text field:** Risk of keyboard covering the inspector on small screens.
3. **Portrait test media:** Host-side rotated MP4s displayed sideways; fixed by letterboxing landscape → 720×1280 in the **debug harness only** (FFmpeg).
4. **Simulator Photos sheets:** On some devices a Photos prompt overlay blocked captures when TCC was unset; mitigated with `simctl privacy grant photos` for QA runs only.

No ReplayKit or FFmpeg export pipeline bugs were identified in this pass.

---

## Fixes applied

| Change | Files |
|--------|--------|
| `StudioMediaRef` + file-based editor constructors (production still uses Photos `AssetEntity`) | `lib/models/studio_media_ref.dart`, `studio_merge_clip.dart`, `video_*_studio_screen.dart` |
| Shorter preview + scroll/keyboard padding on Trim / Annotate / Zoom / Merge | `video_studio_screen.dart`, `video_annotate_studio_screen.dart`, `video_zoom_studio_screen.dart`, `video_merge_studio_screen.dart` |
| Annotate `TextField.scrollPadding` | `video_annotate_studio_screen.dart` |
| Debug-only editors QA harness + capture scripts | `lib/visual_qa_editors_main.dart`, `tool/visual_qa_editors_*.sh` |

---

## Automated verification

- **`flutter analyze`** (models + studio screens + editors harness): **No issues found**
- **`flutter test`:** **27/27 passed**

---

## Production hygiene

- App Store / release builds continue to use `lib/main.dart`.
- `visual_qa_editors_main.dart` asserts `!kReleaseMode`.
- No Photos permission bypass in production services; QA uses local Documents files + optional simulator TCC grant.

---

## Remaining physical-iPhone checks

1. Open each editor from Studio with a real ReplayKit recording (portrait + landscape).
2. Confirm export → Photos for trim / merge / annotate / zoom.
3. Confirm annotate keyboard does not cover Export on SE-class devices with large Dynamic Type.
4. Confirm Guided Zoom drag handle + scrubbing under real device performance.
5. Do not treat Simulator letterboxed samples as a substitute for real vertical screen recordings.
