# Recora With Edit And Redaction — App Store submission

iPhone / App Store only.

## Bundle IDs

| Target | Bundle ID |
|--------|-----------|
| App | `com.screenrecorder.protect` |
| Broadcast | `com.screenrecorder.protect.BroadcastExtension` |
| Setup UI | `com.screenrecorder.protect.BroadcastUploadExtensionSetupUI` |

App Group (all three): `group.com.screenrecorder.protect.shared`

Set your Development Team in Xcode before archiving.

---

## Listing (recording-first positioning)

**Name:** Recora With Edit And Redaction  
**Subtitle:** Screen recorder with Privacy Score  

**Promotional text:**
```
Professional iPhone screen recorder with real quality presets, session metrics, Video Studio editing, optional privacy review, and on-device tools. No account. No cloud upload.
```

**Description:**
```
Recora With Edit And Redaction is a professional screen recorder for iPhone — with smart privacy protection and a built-in Video Studio.

PROFESSIONAL RECORDING
• Reliable ReplayKit full-device capture
• Real quality presets: High / Standard / Efficient (bitrate, scaling, HEVC when available)
• Configurable countdown before Apple’s broadcast menu
• Clear microphone guidance (Apple sheet for broadcast; in-app mic toggle for in-app mode)
• Session summary with actual resolution, codec, bitrate, and frame rate

VIDEO STUDIO
• Trim and aspect presets
• Merge clips
• Text annotations
• Guided zoom
• Social export presets

SMART PRIVACY (OPTIONAL)
• On-device OCR for emails and phone numbers
• Privacy Score and cover regions
• Safe export before sharing
• Post-recording privacy prompt you can disable — never blocks your clips

PRIVATE BY DESIGN
• No account
• No cloud upload of your videos
• Processing stays on your iPhone

Note: Full-device capture requires a physical iPhone. Quality cannot exceed the device screen.
```

**Keywords:**
```
screen recorder,ReplayKit,record screen,privacy,OCR,trim,export,mic,HEVC,iPhone
```

---

## Review notes (4.3 differentiation)

```
PRIMARY PURPOSE: Professional iPhone screen recorder.
Differentiators: real encode quality presets applied in the Broadcast Extension,
session quality reports, Video Studio (trim / merge / annotate / guided zoom /
social exports), and optional on-device privacy OCR/cover workflow.

Unique flow for App Review:
1. Open Recora With Edit And Redaction → Record tab (Start Recording is primary).
2. Choose High/Standard/Efficient → countdown → Apple broadcast picker.
3. After save → session summary with real metrics; optional privacy review.
4. Open Studio tab for trim, merge, annotate, or guided zoom.
5. Privacy tools remain available but never required to access recordings.

No login. No tracking. App Privacy: Data Not Collected.
Do not claim 4K or 60fps unless verified on device for that session.
```

---

## Checklist

- [ ] Public privacy + support pages (no login wall)
  - Privacy: `https://sites.google.com/view/screen-recorder-with-redaction/home`
  - Support: `https://sites.google.com/view/screen-recorder-with-redaction/home`
  - Email: `impro19dev@gmail.com`
- [ ] App Privacy in ASC: Data Not Collected / Tracking = No
- [ ] Screenshots show Record + Studio + Privacy Score / redaction
- [ ] Name = Recora With Edit And Redaction; subtitle = Screen recorder with Privacy Score
- [ ] Physical iPhone test: import clip → scan → cover → export → share
- [ ] Bump `pubspec.yaml` version for each upload
