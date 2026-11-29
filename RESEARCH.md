# Research notes

This document records what was investigated before and during the first
implementation, including the alternatives that were rejected and why. It is
deliberately specific: dates, versions and observed behaviour, not guesses.

## 1. Target environment

**Host.** Omarchy (Arch-based), kernel 7.2.x, Hyprland on Wayland, 16 cores,
15 GiB RAM. Qt 6.12.0, FFmpeg 8 libraries (`libavcodec` 63, `libavformat` 63,
`libavutil` 61, `libswscale` 10), `adb`, `scrcpy` 5.0.1 and `grim` are
installed. `cmake`, `ninja`, `java`, `gradle`, `kotlinc` and `cargo` are not.

**Phone.** Redmi K50i 5G (`xagain`), Android 17 / SDK 37, ARM64 only, custom
ROM (Infinity-X 4.2, unofficial) on a 5.10 kernel with ReSukiSU and several
Zygisk modules. ADB shell runs as uid 2000, SELinux domain `u:r:shell:s0`.
Root is present on the device but is **not** used by this project.

The phone reports a spoofed POCO/`xaga_global` Android 14 fingerprint because
of the Play Integrity modules. Reported properties are therefore not a reliable
description of the running system; version checks rely on `ro.build.version.sdk`
and observed behaviour instead.

## 2. Transport options

| Option | Verdict | Why |
| --- | --- | --- |
| **ADB + scrcpy server** | **Chosen** | No companion app, no root, no MediaProjection prompt, proven low-latency H.264 pipeline, input injection included. |
| KDE Connect | Rejected as a dependency | Requires `kdeconnectd` on the host *and* the KDE Connect Android app on the phone. Neither is installed. Adds a second pairing model and a plugin host for features ADB already provides. |
| Custom Android companion (MediaProjection) | Deferred | Best long-term path for audio and notifications, but needs a JDK + Android SDK toolchain that is not installed, and a signed APK the user must install and update. |
| WebRTC / VNC | Rejected | Higher latency and CPU for a USB-local use case; VNC has no input-injection parity with scrcpy. |
| `scrcpy` binary wrapper | Rejected | Opens its own SDL window; the video would not render inside the Qt UI. The protocol client is implemented directly instead. |

### KDE Connect feature mapping

The request was to integrate KDE Connect "or its features, whichever is
appropriate". Since the plugin model is the valuable part, the features were
re-implemented over ADB:

| KDE Connect feature | Xaga Connect implementation | State |
| --- | --- | --- |
| Screen mirroring | scrcpy video socket + libavcodec | working |
| Remote input | scrcpy control socket | working |
| Clipboard sync | `SET_CLIPBOARD` / `GET_CLIPBOARD` messages | host→phone works; phone→host blocked by Android |
| Media control | `KEYCODE_MEDIA_*` injection | working |
| Volume | `KEYCODE_VOLUME_*` injection + `cmd media_session --get` | restricted by ROM |
| Battery / connectivity | `dumpsys battery` polling | working |
| Share file | `adb push` to `/sdcard/Download` | working |
| Screenshot | `adb exec-out screencap -p` | working |
| Notifications / SMS | would need `dumpsys notification` parsing or a companion app | not implemented |
| Find my phone / ring | would need a companion app or alarm intent | not implemented |
| Run command | deliberately omitted | security |

## 3. Protocol findings (scrcpy 5.0.1)

Verified against the cloned source at `app/src/server.c`, `demuxer.c`,
`control_msg.c`, `device_msg.c` and the Java server under `server/src`.

- Handshake: 64-byte UTF-8 device name, then a 4-byte big-endian codec id.
  `h264` = `0x68323634`, `h265` = `0x68323635`, `av1` = `0x00617631`,
  `vp8` = `0x00767038`, `vp9` = `0x00767039`.
- The server accepts **both** the video and the control socket before it writes
  the device name. Reading the name before opening the control socket deadlocks.
- The server writes a dummy byte first unless `send_dummy_byte=false`. This
  client passes `send_dummy_byte=false`.
- Packet header: 8-byte PTS/flags, 4-byte size. Flags: bit 62 = config packet,
  bit 61 = key frame. PTS mask = `(1 << 61) - 1`.
- Control messages are big-endian: key 14 bytes, text `1 + 4 + utf8`, touch
  32 bytes (pointer id `-1` for a mouse, hover action 7), scroll 21 bytes,
  clipboard set `10 + 4 + utf8`, clipboard get 2 bytes.
- Device messages share the control socket: 1-byte type, 4-byte length, payload.
  Type 0 is clipboard, 1 is clipboard ACK, 2 is UHID output.
- With `clipboard_autosync=true` the server pushes clipboard changes itself and
  **ignores** `GET_CLIPBOARD`. This client sets `clipboard_autosync=false` so
  that "Pull from phone" is an explicit, honest request.

## 4. Device behaviour that shaped the design

These were measured on the target phone, not assumed:

1. **`adb push` works but `/data/local/tmp` is periodically cleaned.** The
   scrcpy server jar disappeared between runs until it was re-pushed. The
   launcher therefore pushes the jar on every session start; it is a 734 KB
   transfer over USB and takes milliseconds.
2. **Absolute volume is blocked for the shell user.** `cmd media_session volume
   --stream 3 --set N` logs
   `AudioHardening volume control ... would be ignored for com.android.server.media (2000)`
   and the stream stays at its previous level. The UI therefore verifies the
   change and explains the restriction instead of pretending it worked.
3. **Volume keys are only routed to media while media is playing.**
   `MediaSessionService` logs `Nothing is playing on the music stream. Skipping
   volume event`. This is standard Android behaviour, not a bug in the client.
4. **Clipboard reads are restricted.** `setClipboardText` succeeds (host→phone),
   but `getPrimaryClip` from the shell process returns null on this build, so
   phone→host sync cannot be verified here. The framing code is covered by a
   unit test instead.
5. **`screencap` and `dumpsys battery` work while the screen is off/asleep.**
6. **Media key injection works.** `KEYCODE_MEDIA_PLAY_PAUSE` reached the active
   `com.lastwave.app` media session and started its playback service.

## 5. Decisions

- C++17 + Qt 6 Quick, `qmake6` + `make` (CMake and ninja are absent).
- Own scrcpy protocol client, no SDL, no `scrcpy` subprocess for video.
- Stock, unmodified scrcpy server jar — no custom APK, no signature checks
  bypassed.
- Explicit "pull clipboard" instead of silent background sync; the host
  clipboard is never overwritten without the user asking.
- GPL-3.0-or-later for the client; Apache-2.0 server attributed in the README.
- Root is never required. Nothing in the code calls `su`.

## 6. Open questions

- Does phone→host clipboard work on stock Android 14/15? Needs a device that
  grants shell clipboard reads.
- Which Android versions allow absolute volume from the shell?
- Is mDNS `_adb-tls-pairing._tcp` discovery reliable enough to replace
  `adb tcpip`? Deferred until wireless is tested on a second network.
