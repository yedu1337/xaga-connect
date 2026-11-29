# Xaga Connect

A local-first Linux ↔ Android companion. It mirrors the phone screen into a
native Qt window over USB or Wi-Fi, forwards keyboard and mouse input, and adds
the everyday conveniences people expect from KDE Connect — clipboard, media
keys, battery state, file transfer, screenshots — without a cloud account, a
bundled Android app, or root.

```
┌──────────────────────────── Linux (Qt 6) ───────────────────────────┐
│  QML UI  ──  ConnectionManager  ──  VideoStream (libavcodec)         │
│                    │                    ▲                            │
│                    │ control socket     │ video socket               │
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

| Feature | State |
| --- | --- |
| USB screen mirroring (H.264, 60 fps) | ✅ tested |
| Keyboard / mouse / touch / scroll injection | ✅ tested |
| Auto-connect on plug-in, USB ↔ Wi-Fi switching | ✅ tested (USB path) |
| Wireless ADB (`adb tcpip`) | ⚠️ implemented, **NOT TESTED** — requires `adb tcpip 5555` |
| Battery / temperature / charging status | ✅ tested |
| Screenshot to host file | ✅ tested |
| Send file to `/sdcard/Download` | ✅ tested |
| Media play/pause/next/prev keys | ✅ tested (dispatched to the media session) |
| Host → phone clipboard | ✅ tested |
| Phone → host clipboard | ⚠️ blocked by Android on this ROM (shell clipboard reads) |
| Absolute volume control | ⚠️ blocked by ROM audio hardening (see below) |
| Audio forwarding | ❌ not implemented |
| Notifications, SMS, remote input | ❌ not implemented |
| Fedora / KDE packaging | ❌ not tested |

## Features

- **Native mirroring.** The scrcpy video stream is decoded in-process with
  libavcodec and painted by a `QQuickItem`; no SDL window, no external player.
- **Input that feels local.** Keyboard, mouse hover/clicks, touch, scroll and
  the Android navigation keys are serialized straight onto the control socket.
- **Quality profiles.** Balanced, high quality, low latency and battery presets
  that map to real encoder parameters.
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
3. The server accepts two sockets (video, control) and writes a 64-byte device
   name followed by a 4-byte codec id.
4. `VideoStream` demuxes 12-byte packet headers, decodes with libavcodec, and
   converts to BGRA for the scene graph.
5. `ControlChannel` serializes input messages and reads clipboard messages back.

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
[SECURITY.md](SECURITY.md).

## Why not KDE Connect?

KDE Connect needs `kdeconnectd` on the host and the KDE Connect Android app on
the phone. Neither was installed on the target, and adding both would mean a
second transport, a second pairing model, and an app the user cannot audit
easily — for features that the ADB channel already exposes. The useful subset
is implemented natively; see [RESEARCH.md](RESEARCH.md) for the evaluation and
[ROADMAP.md](ROADMAP.md) for the optional KDE Connect protocol bridge.

## Phone Screen Toggle

Xaga Connect can turn the physical Android phone display **OFF** while continuing
to mirror and control the phone through the laptop.

- Click the **◐** button in the video toolbar, or press **Ctrl+Shift+S**.
- The phone's physical display turns off; mirroring and all controls continue.
- Click again (or press the shortcut) to turn the display back on.
- The display state resets to ON when a new session starts.
- Uses scrcpy's `SET_DISPLAY_POWER` message — no root required.
- Some ROMs may restrict this; the UI reverts and shows an error if it fails.

## Audio Routing

Xaga Connect can forward phone audio to your laptop speakers.

### Modes

- **Phone** (default): Audio plays through the phone's speaker.
- **Laptop**: Phone audio is forwarded to your laptop's audio output.

### Usage

1. Open the **Tools** tab.
2. Under **AUDIO OUTPUT**, select **Laptop** or **Phone**.
3. The session will briefly reconnect with the new audio setting.

### Notes

- Uses scrcpy's audio forwarding with raw PCM (48kHz, stereo).
- Audio is decoded using FFmpeg and played through Qt Multimedia (QAudioSink).
- Switching audio modes requires a session restart (brief interruption).
- The physical screen state and audio destination are independent controls.
- If audio forwarding fails, the UI reverts to Phone mode.

## License

GPL-3.0-or-later. The on-device server is the unmodified
[scrcpy](https://github.com/Genymobile/scrcpy) server, Apache-2.0.
