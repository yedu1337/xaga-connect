# Architecture

## Overview

Xaga Connect is a single Qt 6 process. It owns an `adb` child process for the
server, two TCP sockets forwarded to the phone, a decode thread, and a scene
graph item that paints decoded frames.

```
main.cpp
 ├─ registers VideoItem ("Xaga 1.0")
 ├─ exposes ConnectionManager as the `backend` context property
 └─ loads qrc:/qml/main.qml

ConnectionManager (UI thread)
 ├─ Adb                 static helpers, short synchronous calls
 ├─ ScrcpyServer        pushes the jar, opens `adb forward`, launches the server
 ├─ VideoStream         owns the video fd and a decode thread
 ├─ ControlChannel      writes control messages, reads device messages
 └─ timers             device tracking, status polling, volume verification
```

## Source layout

| Path | Responsibility |
| --- | --- |
| `src/core/adb.*` | `devices`, `push`, `shell`, `forward`, `connect`, `tcpip`, mDNS listing |
| `src/core/scrcpyserver.*` | server deployment, tunnel, handshake, socket handoff |
| `src/core/videostream.*` | packet demux, libavcodec decode, BGRA conversion |
| `src/core/controlchannel.*` | control message serialization + device message reader |
| `src/core/connectionmanager.*` | state machine, device selection, input mapping, tools |
| `src/core/profiles.h` | quality presets |
| `src/ui/videoitem.*` | `QQuickItem` frame rendering and input translation |
| `qml/*` | window, sidebar, device page, tools page, video stage |

## Session lifecycle

```
disconnected
   │  adb track-devices sees a ready device (auto) or the user presses Connect
   ▼
connecting
   │  push jar → adb forward tcp:N localabstract:scrcpy_<scid>
   │  launch app_process … Server 5.0.1 …
   │  open video socket, open control socket
   │  read 64-byte name, 4-byte codec id
   ▼
streaming ── USB lost, wireless available ──► reconnect over Wi-Fi
   │
   └── user disconnects / control socket EOF / error ──► disconnected | error
```

`ScrcpyServer::start()` is synchronous. It typically takes 1–3 seconds on USB,
during which the UI thread is blocked. This is acceptable for a first version
and is listed as a follow-up in [ROADMAP.md](ROADMAP.md).

### Transport switching

`ConnectionManager::updateDevices()` is fed by `adb track-devices -l` with a
250 ms debounce. When the active transport disappears:

- USB → wireless: if wireless is available and mode is not `usb`, the session is
  torn down and restarted on Wi-Fi after 700 ms.
- wireless → USB: if USB appears and mode is not `wireless`, the session is
  restarted on USB after 1200 ms.

A link loss gets a 1200 ms grace period so a just-restored sibling transport
wins over a lost one.

The enabled wireless host (`ip:5555`) is persisted in
`connection/wirelessHost` and auto-reconnects on app start, after USB↔Wi-Fi
switches, and after idle link losses; the Device page has a manual address
field to reconnect by `ip:5555`.

`mode` is `auto` (prefer USB), `usb` or `wireless`. `auto` also connects when a
device appears, unless the user explicitly disconnected.

## Video path

1. `VideoStream::run()` blocks on `recv()` from the video socket.
2. The first 12 bytes of each packet are parsed: PTS/flags (8 bytes, big-endian)
   and size (4 bytes).
3. The payload is copied into an `AVPacket`, tagged with
   `AV_PKT_FLAG_KEY` when bit 61 is set, and sent to the decoder.
4. `avcodec_send_packet` / `avcodec_receive_frame` yields `AVFrame`s.
5. `sws_scale` converts to BGRA into a **32-byte aligned buffer allocated with
   `av_image_alloc`**. A tightly packed `QImage` is not safe here: swscale's
   SIMD paths may write past the last row, which caused heap corruption during
   development.
6. A `QImage` wraps the buffer with a cleanup callback and is emitted as
   `frameReady` (queued to the UI thread).

The `VideoItem` creates a `QSGTexture` from each frame and updates a
`QSGSimpleTextureNode`. Aspect ratio is preserved with letterboxing; the item
maps window coordinates back to device pixels for input.

## Control path

`ControlChannel` writes big-endian messages on the control socket. Touch input
uses pointer id `-1` (mouse) with hover action 7 for movement and action 0/1/2
for down/move/up. Keyboard events are mapped from Qt keys to Android keycodes in
`ConnectionManager::androidKeycode()`; text is injected separately so IME
composition works.

The same socket carries device→host messages. A dedicated reader thread parses
`type (1) + length (4) + payload` frames and emits `clipboardReceived`. Framing
is covered by `tests/controlchannel_test.cpp`.

## Threading

| Thread | Work |
| --- | --- |
| UI thread | QML, `ConnectionManager`, `adb` calls, `ScrcpyServer` |
| `VideoStream` thread | socket read, decode, BGRA conversion |
| `ControlChannel` reader | device message framing |

`ControlChannel::send()` is guarded by a mutex because UI input and the volume
step timer can both write. `close()` calls `shutdown()` before `close()` so a
blocked `recv()` wakes up, then joins the reader.

## State exposed to QML

`ConnectionManager` exposes properties rather than models: `state`, `transport`,
`mode`, `deviceModel`, `deviceSerial`, `streaming`, `error`, `profile`,
`profiles`, `maxFps`, `bitRate`, `maxSize`, `fps`, `videoWidth`, `videoHeight`,
`usbAvailable`, `wirelessAvailable`, `deviceList`, `batteryLevel`,
`batteryTemperature`, `charging`, `volume`, `volumeMax`, `volumeLocked` and
`lastAction`.

## Error handling

- Any failure before `streaming` moves the state to `error` with a human
  readable message shown in the sidebar.
- If the control socket closes while streaming, the session is stopped with
  "Control channel closed by device".
- Video decode errors are logged and skipped; a bad packet does not kill the
  session.
- `adb` invocations have timeouts and their stderr is surfaced.

## Deliberate limitations

- No audio (the server is started with `audio=false`).
- No recording, no virtual display, no camera mode.
- No companion app, so no notification/SMS/telephony features.
- The server jar stays at `/data/local/tmp/scrcpy-server.jar` after a session.
  It contains no user data; remove it with
  `adb shell rm /data/local/tmp/scrcpy-server.jar`.
