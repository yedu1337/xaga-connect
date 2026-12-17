# Roadmap

Ordered by value, not by effort. Nothing here is promised; the "done" list is
what actually works today.

## Done

- [x] USB mirroring with in-process H.264 decode
- [x] Async connection startup (non-blocking)
- [x] File transfer progress, cancellation, and multi-file queue
- [x] Inline screenshot preview
- [x] Expanded keyboard mapping (40+ keys)
- [x] Opt-in clipboard auto-sync toggle
- [x] Omarchy application launcher integration
- [x] Persistent settings (mode, profile, window geometry)
- [x] Drag-and-drop file transfer
- [x] Inline screenshot preview
- [x] Expanded keyboard mapping (function keys, modifiers, media keys, etc.)
- [x] Opt-in clipboard auto-sync toggle
- [x] Keyboard, mouse, touch, scroll and navigation-key injection
- [x] Quality profiles mapped to real encoder settings
- [x] Device tracking and USB → Wi-Fi fallback
- [x] Battery / temperature / charging readout
- [x] Wireless end-to-end test over `adb tcpip 5555` (one USB pass to
      enable; then the host is remembered in settings and auto-reconnects
      over the shared network / hotspot)
- [x] Screenshot to host file
- [x] File push to `/sdcard/Download`
- [x] Media transport keys
- [x] Host → phone clipboard
- [x] Unit test for device-message framing
- [x] Docs, license, desktop entry

## Next

- [x] **Asynchronous session start.** `ScrcpyServer::start()` now uses a QTimer
      to probe for the handshake instead of blocking the UI thread.
- [x] **Drag and drop file transfer.** `DropArea` added to `VideoStage.qml`.
      Files dropped onto the video area are pushed to `/sdcard/Download`.
- [x] **Screenshot preview.** Inline `Image` preview in `ToolsPage.qml`.
      Shows the last screenshot at 120px height.
- [x] **Clipboard auto-sync toggle.** Opt-in toggle in ToolsPage with 5s poll.
      Documents that Android may block clipboard reads for shell user.
- [x] **Persist settings.** `QSettings` stores connection mode, quality
      profile, and window geometry.
- [x] **Better key mapping.** Added function keys (F1–F12), modifiers
      (Shift, Ctrl, Alt, AltGr, Meta), media keys, volume keys, punctuation,
      navigation, and special characters.

## Later

- [x] **Audio forwarding.** scrcpy audio capture with raw PCM, decoded via
      FFmpeg and played through Qt Multimedia (QAudioSink). Laptop/Phone toggle
      in ToolsPage. Session restart required for mode switching.
- [ ] **TLS wireless pairing.** `adb pair` + mDNS `_adb-tls-pairing._tcp`
      instead of `adb tcpip 5555`, so wireless ADB is encrypted.
- [ ] **Notifications.** Read-only notification mirroring by parsing
      `dumpsys notification`; dismissing requires a companion app.
- [ ] **Optional companion app.** A small Android app could add notifications,
      SMS, telephony, audio capture and reliable clipboard sync. It would be
      optional and never a dependency for mirroring.
- [ ] **Optional KDE Connect bridge.** If a user already runs `kdeconnectd`,
      expose clipboard and notifications through its D-Bus API instead of
      duplicating them. This is a bridge, not a dependency: Xaga Connect must
      keep working without KDE Connect installed.
- [ ] **Packaging.** Arch `PKGBUILD`, Fedora spec, Flatpak manifest, AppStream
      metadata, icon.
- [ ] **Multi-device support.** A device picker and per-device windows.
- [ ] **Recording.** `adb shell screenrecord` or an in-process encoder.
- [ ] **Accessibility.** Keyboard navigation for the sidebar and toolbar,
      screen-reader labels.

## Explicitly out of scope

- Root-only features, SELinux changes, kernel or partition changes.
- Bypassing Play Integrity, Hide My Apps, or any anti-tamper mechanism.
- Cloud relay, remote access, or any traffic that leaves the LAN.
- Bundling or redistributing the scrcpy server jar; it is taken from the
  distribution package.
