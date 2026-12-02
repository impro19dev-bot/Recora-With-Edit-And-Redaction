# Phase 3B-2 — Physical iPhone Test Checklist

**Status:** Not executed.

## Text overlays
- [ ] Add multiple text layers; edit content  
- [ ] Size / color / align / outline / background apply in preview  
- [ ] Export shows same relative placement on portrait recording  
- [ ] Export shows same relative placement on landscape recording  
- [ ] Font readable; outline/background visible  

## Shapes
- [ ] Arrow endpoints drag; export matches direction  
- [ ] Rectangle / circle stroke visible in export  
- [ ] Highlight semi-transparent region correct  

## Timing
- [ ] Overlay only appears between start/end  
- [ ] Range slider seek + play confirms window  
- [ ] Min duration enforced (~0.2s)  

## Interaction / UI
- [ ] Drag move + resize handle work  
- [ ] Delete layer works  
- [ ] iPhone SE: no RenderFlex overflow; Export reachable  

## Export / resilience
- [ ] Original clip unchanged in Photos  
- [ ] Cancel mid “Rendering overlays…” / “Compositing…”  
- [ ] Low storage fails gracefully  
- [ ] Audio still present after annotate export  

## Regression
- [ ] Record still works  
- [ ] Edit (trim) Studio still works  
- [ ] Merge still works  
- [ ] OCR / Cover / safe export still work  
