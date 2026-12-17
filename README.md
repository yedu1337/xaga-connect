# Xaga Connect

A local-first Linux ↔ Android companion. It mirrors the phone screen into a
native Qt window over USB or Wi-Fi, forwards keyboard and mouse input, and adds
the everyday conveniences people expect from KDE Connect — clipboard, media
keys, battery state, file transfer, screenshots, phone audio — without a cloud
account, a bundled Android app, or root.

```
┌──────────────────────────── Linux (Qt 6) ───────────────────────────┐
│  QML UI  ──  ConnectionManager  ──  VideoStream (libavcodec)         │
│                    │                    ▲                            │
│                    │ control socket     │ video socket               │
│                    │                    │ audio socket (raw PCM)     │
└────────────────────┼────────────────────┼────────────────────────────┘
                     │  adb forward       │
                ┌────▼────────────────────▼────┐
                │  scrcpy-server (stock 5.0.1) │   runs as uid 2000
                │  Android 7+ · ARM64          │   no root, no companion app
                └──────────────────────────────┘
```

## Status

Tested on the development device (Redmi K50i 5G, Android 17 / SDK 37, ARM64,
unrooted shell context) over USB on Omarchy (Arch-based, Wayland/Hyprland).
See [TESTING.md](TESTING.md) for the observed evidence and untested cases.

| Feature | State |
| --- | --- |
| USB screen mirroring (H.264) | ✅ tested; 90 fps profile verified live |
| Keyboard / mouse / touch / scroll injection | ✅ tested |
| Phone navigation / power / volume keys | ✅ tested |
| Auto-connect on plug-in, USB ↔ Wi-Fi switching | ✅ tested (USB path and Wi-Fi fallback) |
| Wireless ADB (`adb tcpip`) | ✅ tested; requires one USB pass, then persists (phone hotspot) |
| Battery / temperature / charging status | ✅ tested |
| Screenshot to host file | ✅ tested |
| Send file to `/sdcard/Download` | ✅ tested, including multi-file and cancellation |
| Media play/pause/next/prev keys | ✅ tested (dispatched to the media session) |
| Host → phone clipboard | ✅ tested (server confirms `Device clipboard set`) |
| Phone → host clipboard | ⚠️ blocked by Android on this ROM (shell clipboard reads) |
| Absolute volume control | ⚠️ blocked by ROM audio hardening (see below) |
| Phone audio → laptop speakers | ✅ tested objectively; subjective latency not confirmed by the assistant |
| Notifications, SMS, remote input | ❌ not implemented |
| Fedora / KDE packaging | ❌ not tested |

## Features

- **Native mirroring.** The scrcpy video stream is decoded in-process with
  libavcodec and painted by a `QQuickItem`; no SDL window, no external player.
- **Input that feels local.** Keyboard, mouse hover/clicks, touch, scroll and
  the Android navigation keys are serialized straight onto the control socket.
- **Nothing over the phone image.** Playback controls live in the blank gutters
  beside the mirror; the side panel can be compacted, hidden, and restored
  without covering the video.
- **Quality profiles.** Balanced, high, low latency, Smooth 90, High refresh
  120 and Battery presets that map to real encoder parameters. Changing the
  profile restarts the session because these are server startup arguments.
- **Device awareness.** `adb track-devices` keeps the UI in sync and switches
  transport automatically when the cable is pulled or plugged.
- **KDE-Connect-style tools.** Clipboard send/pull, media transport, volume,
  file push, screenshot, battery/thermal readout — implemented over the same
  ADB channel instead of adding a second daemon and an Android app.

## Requirements

- Linux with Qt 6.5+ (developed against 6.12), FFmpeg 6+ development headers.
- `adb` (android-tools) and a stock `scrcpy` package (for
  `/usr/share/scrcpy/scrcpy-server`).
- Android 7.0+ (API 24+), ARM64, USB debugging enabled.

## Build

```sh
git clone <your-fork> xaga-connect
cd xaga-connect
mkdir build && cd build
qmake6 ../xaga-connect.pro
make -j"$(nproc)"
./xaga-connect
```

Dependencies per distribution and udev setup are in
[INSTALLATION.md](INSTALLATION.md).

## How it works

1. `ConnectionManager` watches `adb track-devices`.
2. `ScrcpyServer` pushes the stock server jar to `/data/local/tmp`, opens an
   `adb forward` tunnel, and launches `app_process com.genymobile.scrcpy.Server`.
3. The server accepts a video socket, a control socket and (when enabled) an
   audio socket, then writes a 64-byte device name followed by codec ids.
4. `VideoStream` demuxes 12-byte packet headers, decodes with libavcodec, and
   converts to BGRA for the scene graph. With casting paused it drains the
   socket but skips decode and display, flushing the decoder on resume.
5. `ControlChannel` serializes input messages and reads clipboard messages back.
6. `AudioStream` strips scrcpy's 12-byte audio headers and feeds raw PCM to
   `QAudioSink`. Phone/Laptop switches only mute/unmute local playback; the
   capture socket stays open for the whole session.

See [ARCHITECTURE.md](ARCHITECTURE.md) for the protocol details.

## Launching from the Application Menu

Xaga Connect is integrated into the Omarchy application launcher. Open the
launcher, type "Xaga Connect", and select the entry. The application starts
directly without opening a terminal.

- Desktop entry: `~/.local/share/applications/xaga-connect.desktop`
- Icon: `~/.local/share/icons/hicolor/256x256/apps/xaga-connect.png`

See [LAUNCHER.md](LAUNCHER.md) for details on rebuilding and updating the launcher.

Local-only, no telemetry, no cloud, no root. Wireless ADB is unencrypted on the
LAN and is only enabled after an explicit confirmation. See
[SECURITY.md](SECURITY.md). The enabled host is remembered and auto-reconnects
on start, so one USB pass is enough per device or hotspot.

## Why not KDE Connect?

KDE Connect needs `kdeconnectd` on the host and the KDE Connect Android app on
the phone. Neither was installed on the target, and adding both would mean a
second transport, a second pairing model, and an app the user cannot audit
easily — for features that the ADB channel already exposes. The useful subset
is implemented natively; see [RESEARCH.md](RESEARCH.md) for the evaluation and
[ROADMAP.md](ROADMAP.md) for the optional KDE Connect protocol bridge.

## Screen, privacy, and phone controls

No floating overlay covers the mirrored phone screen.

- Small buttons sit in the blank gutters beside the mirror: Back, Home,
  Recents, Power on the left; Volume down, Volume up, phone-screen toggle,
  privacy pause, and both-display toggle on the right. They are only drawn when
  the gutter is wide enough, and their width follows the available gutter.
- **◐** turns the physical phone panel off while the laptop mirror keeps
  rendering and touch/keyboard control stay active. Press again to wake the
  phone. **Ctrl+Shift+S** does the same while the video has focus.
- **⧉** pauses casting for privacy: decoding and painting stop, the mirror is
  replaced by a local notice, and the same button or Tools → **DISPLAY &
  PRIVACY** resumes it. The phone screen, ADB link, control channel, and audio
  stay active. Stock scrcpy 5.0.1 has no source-level pause message, so video
  bytes still arrive over USB but are discarded before decoding; nothing from
  the phone is displayed while paused.
- **◑** blanks both the phone panel and the laptop mirror while the USB link
  and audio stay active. With the mirror off, only that same **◑** button stays
  in the right gutter; press it again to turn both displays back on. Tools →
  **DISPLAY & PRIVACY** has the equivalent toggle.
- The toggle uses scrcpy's own `SET_DISPLAY_POWER` control message. It changes
  the physical panel power mode without asking PowerManager to sleep, so the
  mirror and the control channel (touch and keyboard) stay usable with the panel
  completely off. Do not enable scrcpy's `stay_awake` (`-w`, server
  `stay_awake=true`) for this path: it sets `stay_on_while_plugged_in`, which
  made touch unresponsive while the panel was off on the tested Android 17 ROM.
  No root or system partition changes are involved.
- The side panel is built from shared card/button components and scrolls where
  needed; it has compact (288 px) and full (360 px) widths. The layout was
  checked at 1920×1080 and at the 900×560 minimum window size with the phone's
  portrait video ratio (~0.435); the Tools page scrolls and the gutter buttons
  remain reachable.
- The sidebar header has a shrink/expand button (`«` / `»`), a hide-panel
  button, and a phone-controls visibility button. **Ctrl+Shift+D** toggles the
  whole side panel; **Ctrl+Shift+C** toggles the gutter buttons. These choices
  are persisted locally.
- The mirror and casting are reset to ON when a new session starts or the app
  exits cleanly. The panel state is owned by the app for the lifetime of the
  session; scrcpy's server keeps the display off even if Android tries to wake
  it, and restores it on a normal disconnect or app exit.

## Audio routing

Xaga Connect forwards phone playback audio to the laptop speakers.

### Modes

- **Phone** (default): audio plays through the phone's speaker.
- **Laptop**: phone audio is forwarded to the laptop's audio output.

### Usage

1. Open the **Tools** tab.
2. Under **AUDIO OUTPUT**, select **Laptop** or **Phone**.
3. No reconnect is needed — the PCM socket stays open and local playback is
   muted or unmuted in place.

### Notes

- Uses scrcpy audio with `audio=true audio_codec=raw audio_source=playback
  audio_dup=true` (48 kHz stereo PCM).
- Playback uses Qt Multimedia's `QAudioSink` in callback mode with an 8192-byte
  buffer. No call audio, microphone, or clipboard content is logged.
- The physical screen state, laptop mirror, and audio destination are
  independent controls.

## License

GPL-3.0-or-later. The on-device server is the unmodified
[scrcpy](https://github.com/Genymobile/scrcpy) server, Apache-2.0.
