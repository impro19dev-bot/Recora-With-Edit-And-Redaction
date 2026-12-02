# Phase 3A — Physical iPhone Test Checklist

**Status:** Not executed in the development environment.

## Studio — Trim
- [ ] Open Clips → clip → **Edit in Studio**
- [ ] Drag start/end; selected duration updates correctly
- [ ] Preview play stays sensible within selection
- [ ] Export trimmed clip; **original still exists** in Photos
- [ ] New clip duration matches selection (±~0.2s)
- [ ] Audio present and in sync on trimmed export

## Studio — Aspect presets
For a landscape screen recording:

| Preset | Fit | Fill |
|--------|-----|------|
| Original | ☐ plays, correct aspect | n/a |
| 9:16 | ☐ padded, no crop | ☐ cropped sides OK |
| 16:9 | ☐ matches landscape | ☐ may crop top/bottom |
| 1:1 | ☐ square with pads | ☐ square with crop |

- [ ] Fit never cuts important UI you expect to keep  
- [ ] Fill warning understood (edges may crop)

## Studio — Quality
- [ ] Efficient export smaller than High (same trim/aspect)
- [ ] High looks sharper than Efficient
- [ ] Export fails gracefully on low storage (message, no crash)

## Studio — Errors / cancel
- [ ] Start export → Cancel (if available) → no crash; toast/cancel state
- [ ] Very short selection (<0.2s) blocked with message
- [ ] Large multi-minute clip exports without app kill (memory)

## Integration / regression
- [ ] Record tab still primary; Start Recording works
- [ ] Cover Info / OCR / safe export still work
- [ ] OCR cover dialog: Entire clip vs This moment only
- [ ] Pending broadcast import still succeeds after multiple recordings (cleanup does not delete pending file)

## Verify exported file properties
- [ ] Resolution matches expected aspect
- [ ] Duration ≈ trim selection
- [ ] Plays in Photos
- [ ] Audio track present when source had mic audio
