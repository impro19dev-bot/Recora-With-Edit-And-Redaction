# Phase 3B-3 — Physical iPhone Test Checklist

**Status:** Not executed.

## Guided Zoom basics
- [ ] Clips → Guided Zoom opens editor  
- [ ] Default segment zooms in preview while playing  
- [ ] Drag orange handle moves zoom center  
- [ ] Scale slider 1×–max updates preview readout  
- [ ] Max scale respects resolution (no crash at high zoom)  

## Timing & keyframes
- [ ] RangeSlider start/end changes when zoom applies  
- [ ] Ease In/Out vs Linear look different on export  
- [ ] Return to 1× restores full frame after segment  
- [ ] Multiple segments work in one export  
- [ ] Keyframe at playhead affects motion  

## Preview ↔ export
- [ ] Portrait recording: export motion matches preview center/scale  
- [ ] Landscape recording: same  
- [ ] Output resolution/aspect matches source (stable frame size)  
- [ ] Audio present and in sync  

## Resilience / UI
- [ ] Original clip unchanged in Photos  
- [ ] Cancel mid-encode  
- [ ] iPhone SE: no RenderFlex overflow; Export reachable  
- [ ] Long clip (>3 min) completes without kill  

## Regression
- [ ] Record still works  
- [ ] Trim Studio (3A) still works  
- [ ] Merge (3B-1) still works  
- [ ] Annotate (3B-2) still works  
- [ ] OCR / Cover / safe export still work  

## Quality honesty
- [ ] At 3–4×, softness/pixelation is acceptable for demos (expected; not a defect if source lacks detail)  
