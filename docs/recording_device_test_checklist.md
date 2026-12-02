# Physical iPhone — Recording Verification Checklist

**Status:** Not executed in the development environment. Complete on a signed build with ReplayKit extensions.

## Before testing
- [ ] Install on a **physical iPhone** (not Simulator)
- [ ] Confirm Broadcast Extension + App Group entitlements are signed
- [ ] Grant Photos + Microphone when prompted
- [ ] Note device model + iOS version

## Preset encode differences
For each preset, record ~20–30 seconds of a busy screen (Settings scrolling):

| Check | High | Standard | Efficient |
|-------|------|----------|-----------|
| Session summary shows matching **Preset** | ☐ | ☐ | ☐ |
| **Resolution** ≤ screen; Efficient long edge ≤ 1280 | ☐ | ☐ | ☐ |
| **Measured bitrate** near target (10 / 6 / 3.5 Mbps order) | ☐ | ☐ | ☐ |
| File size: High ≥ Standard ≥ Efficient (same duration) | ☐ | ☐ | ☐ |
| Codec: High prefers HEVC when available else H.264 | ☐ | ☐ | ☐ |
| Plays correctly in Photos | ☐ | ☐ | ☐ |

## HEVC fallback
- [ ] On a HEVC-capable device, High reports HEVC (or H.264 if probe/fallback engaged)
- [ ] Recording still completes if HEVC is refused (H.264 fallback)

## Audio / sync
- [ ] Mic ON in Apple sheet → voice present and roughly lip-synced with UI motion
- [ ] Mic OFF → usable video (may be silent); no truncated/corrupt file
- [ ] In-app mic toggle only affects **in-app** capture, not broadcast sheet

## Reliability
- [ ] 3+ minute recording completes and imports
- [ ] Pause/resume via Control Center (if used) ends in a playable file or clear error
- [ ] Force-quit app mid-broadcast; stop from status bar; reopen → import or clear error (no crash loop)
- [ ] Rapid Start → Cancel countdown does not leave stuck `requested` status
- [ ] After several recordings, App Group `Recordings/` does not grow unbounded (cleanup keeps newest ~8)

## Session summary honesty
- [ ] Resolution / codec / bitrate / fps / duration / size match what Photos or Files inspector shows (approx.)
- [ ] Bitrate label shows **measured** value and target

## Persistence
- [ ] Change preset in UI → start recording → summary preset matches selection
- [ ] Relaunch app → last preset still selected

## Failures to log (do not mark pass)
- Black frames on DRM video (expected OS limitation)
- Cannot stop broadcast from inside the app (expected)
- Simulator ReplayKit (unsupported)
