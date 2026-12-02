# Phase 3B-1 — Physical iPhone Test Checklist

**Status:** Not executed.

## Merge basics
- [ ] Clips → Merge icon opens Merge Studio  
- [ ] Clip sheet → Merge clips seeds timeline with that clip  
- [ ] Add clips picker multi-selects and appends  
- [ ] Drag reorder updates order; export order matches list  
- [ ] Thumbnails and durations display correctly  

## Export quality
- [ ] Merge ≥2 screen recordings → new Photos item “Merged Clip”  
- [ ] Original clips still present and unchanged  
- [ ] Approx duration = sum of sources (±1s)  
- [ ] Audio present when sources had mic; silent where source had none  
- [ ] A/V stay in sync across boundaries  
- [ ] Mixed portrait + landscape: Fit pads, no unexpected crop  
- [ ] High vs Efficient file size differs  

## Errors / cancel / storage
- [ ] Cancel during “Normalizing…” — no crash; toast  
- [ ] Cancel during “Merging…” — no crash  
- [ ] Low storage surfaces empty-file / failure message  
- [ ] 3+ minute total does not kill the app  

## Layout
- [ ] iPhone SE: no RenderFlex overflow; Export reachable  
- [ ] Larger iPhones: timeline + export bar usable  

## Regression
- [ ] Record tab still primary; recording works  
- [ ] Edit in Studio (3A trim) still works  
- [ ] OCR / Cover info / safe export still work  
