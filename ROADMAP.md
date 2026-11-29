# Roadmap

Ordered by value, not by effort. Nothing here is promised; the "done" list is
what actually works today.

## Done

- [x] USB mirroring with in-process H.264 decode
- [x] Keyboard, mouse, touch, scroll and navigation-key injection
- [x] Quality profiles mapped to real encoder settings
- [x] Device tracking and USB → Wi-Fi fallback
- [x] Battery / temperature / charging readout
- [x] Screenshot to host file
- [x] File push to `/sdcard/Download`
- [x] Media transport keys
- [x] Host → phone clipboard
- [x] Unit test for device-message framing
- [x] Docs, license, desktop entry

## Next

- [ ] **Wireless end-to-end test.** Enable `adb tcpip`, verify streaming and
      input over Wi-Fi, measure latency, then mark it supported.
- [ ] **Asynchronous session start.** Move `ScrcpyServer::start()` to a worker
      so the UI does not freeze for 1–3 s.
- [ ] **Drag and drop file transfer.** The `adb push` path exists; wire it to
      `DropArea` and show progress.
- [ ] **Screenshot preview.** Show the capture inline with "Open" / "Copy path".
- [ ] **Clipboard auto-sync toggle.** Opt-in device → host sync for users whose
      devices permit clipboard reads, with a size cap and no logging.
- [ ] **Persist settings.** Remember profile, mode and window geometry with
      `QSettings`.
- [ ] **Better key mapping.** Media keys, function keys, AltGr and dead keys.

## Later

- [ ] **Audio forwarding.** Requires `audio=true` on the server plus an
      `QAudioSink` (or PipeWire) output path; the protocol is already available
      in scrcpy 5.x. Expect a separate latency budget.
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
