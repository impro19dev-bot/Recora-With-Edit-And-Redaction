# BroadcastUploadExtension setup (Recora With Edit And Redaction)

## Apple Developer identifiers (existing — do not invent new ones)

| Target | Bundle ID |
|--------|-----------|
| App (Runner) | `com.screenrecorder.protect` |
| Broadcast Upload | `com.screenrecorder.protect.BroadcastExtension` |
| Setup UI | `com.screenrecorder.protect.BroadcastUploadExtensionSetupUI` |
| App Group | `group.com.screenrecorder.protect.shared` |

> Note: All targets share the App Group `group.com.screenrecorder.protect.shared`
> (Debug and Release). Enable this App Group on each App ID in Apple Developer /
> provisioning before archiving.

## App Groups on each App ID

Each of the three App IDs must include App Groups with
`group.com.screenrecorder.protect.shared` checked (already present in
current Team Provisioning Profiles).

## Notes

- Local Xcode target/folder names (`BroadcastUploadExtension`, etc.) are unchanged; only Bundle IDs / App Group strings must match Apple Developer.
- Flutter ↔ native channel: `azrecorder/replaykit`
- ReplayKit picker key: `ReplayKitBroadcastExtensionBundleId` in `Runner/Info.plist`
