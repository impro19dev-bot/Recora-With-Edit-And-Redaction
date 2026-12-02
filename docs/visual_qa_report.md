# Visual QA Report — Premium Dark UI

**Date:** 2026-11-20  
**Devices (simulators, actual launches):**
- iPhone SE (3rd generation) — `docs/visual_qa_screenshots/se/`
- iPhone 15 — `docs/visual_qa_screenshots/ip15/`
- iPhone 16 Pro Max — `docs/visual_qa_screenshots/ip16pm/`

Harness: `lib/visual_qa_main.dart` + `tool/visual_qa_run_device.sh` (simctl PNGs, not mockups).

---

## Screenshots captured

| Screen | SE | iPhone 15 | 16 Pro Max |
|--------|----|-----------|------------|
| Record | `01_record.png` | yes | yes |
| Studio | `02_studio.png` | yes | yes |
| Clips | `03_clips.png` | yes | yes |
| Settings | `04_settings.png` | yes | yes |
| Privacy Shield | `05_privacy_shield.png` | yes | yes |
| Merge (empty / no library) | `07_merge_editor_empty.png` | yes | yes |
| Trim / Annotate / Zoom editors | **Not captured** | — | — |

Trim, Text & Annotations, and Guided Zoom editors require a readable Photos video asset. On these simulators PhotoKit stayed on limited / non-readable access without an interactive “Allow Full Access” tap (Automation/Accessibility not granted to the agent), so those routes were not opened with real clips.

---

## Issues discovered

1. **SE RenderFlex overflow (74px)** in `_BroadcastStatusChip` when status was `Simulator — use a real iPhone` inside the capture ring.
2. **Privacy Shield** pushed routes had no Scaffold / close control (system back only).
3. **Studio hub** called Photos reload in `initState` while living in an `IndexedStack`, which could present the iOS “Additional Access” sheet over the Record tab.
4. **Studio on SE:** Guided Zoom + Privacy tiles sit below the first viewport (scroll required); Text & Annotations sat tight against the bottom nav before padding tweak.
5. **Status chip** ellipsis produced awkward `Ready to rec…` on narrow rings.
6. **Clips** correctly shows Photos-required empty state when access is not granted (expected; not a layout bug).
7. **Editor screenshots** blocked on Simulator without interactive full Photos access.

---

## Fixes applied

| Fix | File(s) |
|-----|---------|
| Constrain status chip + ellipsis + shorter simulator / chip labels | `lib/screens/record/record_screen.dart` |
| Privacy Shield `Scaffold` + close when `canPop` | `lib/screens/privacy/privacy_screen.dart` |
| Public `MainShellState.selectTab` (+ optional skip Photos prompt) | `lib/screens/home/main_shell.dart` |
| Defer Studio Photos reload until tab selected; more list bottom padding | `lib/screens/studio/studio_hub_screen.dart` |
| Visual QA harness + capture scripts | `lib/visual_qa_main.dart`, `tool/visual_qa_*.sh` |

Recording and editing pipelines were not removed or redesigned beyond the layout/navigation fixes above.

---

## Automated results

- **`flutter test`:** All **27** tests passed.
- **`flutter analyze`:** Production screens under this pass are clean; remaining **info**-level `use_build_context_synchronously` notes exist only in the QA harness (`lib/visual_qa_main.dart`).

---

## Feature discoverability (from live screens)

- **Record** remains primary (default tab, large CAPTURE ring, quality presets, quick chips to Studio / Privacy / Clips).
- **Studio** hero + EDIT tiles for Trim & Aspect, Merge, Text & Annotations, Guided Zoom; PRIVACY SHIELD section with Privacy Shield + Cover a clip.
- Each tool has a distinct icon tile and `onTap` entry (clip picker / push). Verified visually on Studio hub; editor chrome needs physical/device Photos grant for full screenshot proof.

---

## Remaining physical-iPhone requirements

1. **Screen recording** end-to-end (ReplayKit) — simulators cannot record.
2. Grant **Photos Full Access**, then open and screenshot:
   - Trim & Aspect editor  
   - Merge with ≥2 clips  
   - Text & Annotations editor  
   - Guided Zoom editor  
3. Confirm keyboard avoidance on annotate text fields and export sheets.
4. Confirm no overflow on SE-class physical height with Dynamic Type larger sizes.
5. Confirm bottom-nav hit targets with home indicator / case.

Until (2) is done on a device (or a Simulator with manually accepted Full Access), do **not** treat Trim / Annotate / Zoom visual QA as complete.
