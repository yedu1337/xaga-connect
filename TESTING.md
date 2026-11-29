# Testing

Everything below was executed on the development host and phone unless marked
**NOT TESTED**. Results are reported as they were observed, including failures.

## Environment

| | |
| --- | --- |
| Host | Omarchy (Arch-based), kernel 7.2.x, Hyprland/Wayland |
| Qt | 6.12.0 |
| FFmpeg | libavcodec 63.1.102, libavutil 61.1.102, libswscale 10.1.102 |
| Phone | Redmi K50i 5G (`xagain`), Android 17 / SDK 37, ARM64 |
| ROM | Infinity-X 4.2 (unofficial), unrooted shell context |
| Connection | USB |

## Automated

### Device-message framing

```sh
cd tests
qmake6 tests.pro
make -j4
QT_FORCE_STDERR_LOGGING=1 ./controlchannel_test
```

```
PASS: clipboard framing (chunked 10 KiB + ack + second message)
```

The test uses a Unix socketpair and covers: a 10 KiB clipboard payload split
into 1000-byte writes, an ACK frame interleaved before it, and a second message
on the same connection.

### Build

```sh
mkdir -p build && cd build
qmake6 ../xaga-connect.pro && make -j8
```

Builds with `-Wall -Wextra` and no warnings from project sources.

### AddressSanitizer

```sh
mkdir build-asan && cd build-asan
qmake6 ../xaga-connect.pro \
    "QMAKE_CXXFLAGS+=-fsanitize=address -fno-omit-frame-pointer -g" \
    "QMAKE_LFLAGS+=-fsanitize=address"
make -j8
ASAN_OPTIONS=detect_leaks=0 ./xaga-connect
```

Run for 20 s while streaming. No AddressSanitizer report after the swscale
buffer fix. Before the fix, the process aborted with
`malloc(): corrupted top size` / `corrupted size vs. prev_size`, traced to
`sws_scale` writing past a packed `QImage` buffer.

## Manual

| Check | Command / action | Result |
| --- | --- | --- |
| ADB device visible | `adb devices -l` | `device` |
| Server deploy | app start | jar pushed, `[server-out] Device: [Xiaomi] Redmi …` |
| Handshake | app start | state → `streaming`, codec `h264` |
| Video | app window | live mirror, `[decode] first frame 696 x 1600` |
| Frame rate | overlay | 50–60 fps on a static screen, ~56 fps sustained |
| Keyboard | type in a phone text field | text appears |
| Mouse | click, drag, scroll | taps, swipes, scroll work |
| Nav keys | toolbar Back/Home/Recents | work |
| Power / screen off | toolbar ◐ | display power toggles |
| Auto-connect | replug USB | reconnects without pressing Connect |
| Battery | Tools → Status | `56% · 37.0°C · charging`, matches `dumpsys battery` |
| Screenshot | Tools → Save screenshot | 1080×2460 PNG written, 103 KB |
| File push | Tools → Send file | file present in `/sdcard/Download`, contents match |
| Media key | Tools → Play / Pause | `MediaSessionService` dispatched to the active session |
| Clipboard host → phone | Tools → Send host clipboard | server logs `Device clipboard set` |
| Clipboard phone → host | Tools → Pull from phone | no message; platform restriction (see below) |
| Volume | slider | phone refuses the change; UI reports it |
| Wireless | — | **NOT TESTED — REQUIRES PHYSICAL DEVICE / NETWORK CHANGE** |
| Audio | — | **NOT TESTED — NOT IMPLEMENTED** |
| Fedora build | — | **NOT TESTED** |
| Flatpak / packaging | — | **NOT TESTED** |

## Known failures and why

### Phone → host clipboard

`GET_CLIPBOARD` is sent and the server handles it, but `getPrimaryClip` from the
shell user returns null on this Android 17 build, so no device message arrives.
The client shows "No clipboard received — Android restricts clipboard reads for
the shell user" after 2.2 s. The framing code itself is verified by the unit
test above.

### Absolute volume

```
AS.HardeningEnforcer: AudioHardening volume control for api 100 would be
ignored for com.android.server.media (2000), level: partial usage: 0
```

`cmd media_session volume --set N` is accepted but has no effect. Injecting
`KEYCODE_VOLUME_DOWN` is also skipped when nothing is playing:

```
MediaSessionService: Nothing is playing on the music stream. Skipping volume event
```

The app injects volume key events (the same path as the hardware buttons) and
then verifies the result. If the level did not change it sets `volumeLocked`,
restores the real value, and shows a warning. No bypass is attempted.

## Regression checklist before a release

1. `make` in `build/` and `tests/`.
2. `./controlchannel_test` passes.
3. USB session: video, keyboard, mouse, nav keys.
4. Replug the cable while streaming: session recovers.
5. Screenshot and file push to a clean phone.
6. Quit the app: no `adb` server process, no stale `adb forward` entries
   (`adb forward --list`), phone screen still on.
