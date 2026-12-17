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
on the same connection. Rerun after the latest audio/UI work: exit status 0.

### Build

```sh
mkdir -p build && cd build
qmake6 ../xaga-connect.pro && make -j8
```

Builds with `-Wall -Wextra`; the latest rebuild produced no project warnings.

### AddressSanitizer

```sh
mkdir build-asan && cd build-asan
qmake6 ../xaga-connect.pro \
    "QMAKE_CXXFLAGS+=-fsanitize=address -fno-omit-frame-pointer -g" \
    "QMAKE_LFLAGS+=-fsanitize=address"
make -j8
ASAN_OPTIONS=detect_leaks=0 ./xaga-connect
```

Ran for 20 s while streaming. No AddressSanitizer report after the swscale
buffer fix. Before the fix, the process aborted with
`malloc(): corrupted top size` / `corrupted size vs. prev_size`, traced to
`sws_scale` writing past a packed `QImage` buffer.

## Manual

| Check | Command / action | Result |
| --- | --- | --- |
| ADB device visible | `adb devices -l` | `device`, `EMCQTWFUIBVOIJOF`, authorized |
| Server deploy | app start | stock scrcpy 5.0.1 jar pushed; `[server-out] Device: [Xiaomi] Redmi …` |
| Handshake | app start | state → `streaming`, codec `h264` |
| Video | app window | live mirror, `[decode] first frame 696 x 1600` |
| Frame rate | Device tab status / server args | Smooth 90 persisted; `max_fps=90 max_size=1600 video_bit_rate=12000000`, ~90 fps observed |
| Keyboard | type in a phone text field | text appears |
| Mouse | click, drag, scroll | taps, swipes, scroll work |
| Nav keys | gutter buttons Back/Home/Recents | work on the unlocked phone |
| Power / volume keys | gutter ⏻ / − / + | `mWakefulness=Asleep ↔ Awake`; media stream level changes while audio is active |
| Phone screen only (◐) | right gutter button | built-in `state OFF`, scrcpy `state ON`, `mWakefulness=Awake`; laptop mirror pixels stayed live; second tap → built-in `state ON` and mirror pixels live. Log: `[screen] setScreenOn false from true` then `... true from false` |
| Blank both displays (◑) | right gutter button | built-in `state OFF`, scrcpy `state ON`, `mWakefulness=Awake`; laptop shows `Laptop display off / Press » on the right to turn both displays on`; only ◑ remains in the right gutter; same button → built-in/scrcpy `state ON`, `Awake`, mirror pixels live |
| Privacy pause (⧉) | right gutter button and Tools card | center OCR: `Casting paused / Nothing from the phone is shown here / Press ⧉ on the right to resume`; phone stayed `mScreenState=ON`, `mWakefulness=Awake`; log `[casting] setCasting false`, then `true` with mirror pixels restored. Stock scrcpy cannot pause at source; frames are discarded locally |
| Side panel remodel | live 1920×1080 host and 900×560 logical minimum window | Device/Tools tabs and shared cards render at both sizes; Tools page scrolls instead of clipping; five gutter buttons remain visible at minimum size; no `TypeError` / `ReferenceError` in the app log |
| Phone controls layout | live window | compact buttons in the side gutters, biased toward the lower half; no overlay on the mirror |
| Hide phone controls | sidebar visibility button | config `ui/sideControlsVisible` changed `true ↔ false`; gutter button pixels became plain background and returned; no QML errors |
| Compact / hide side panel | sidebar header buttons | config `ui/sidebarCompact=true`; compact width 288 px, full 360 px; panel shrinks and can be hidden; keyboard shortcuts implemented but not separately driven |
| Ctrl+Shift+S | focused video | toggles phone screen like ◐ |
| Physical screen-state sync | sleep the phone externally, wait for status poll | `[screen] synced from device to false` / `true`; parser now reads `DisplayDeviceInfo{"Built-in Screen" ... state`, so a panel-only power-off is tracked correctly |
| Auto-connect | replug USB | reconnects without pressing Connect |
| Battery | Tools → Status | matches `dumpsys battery` |
| Screenshot | Tools → Save screenshot | PNG written to the chosen host path |
| File push | Tools → Send file | file present in `/sdcard/Download`, contents match |
| Multi-file drop | drag two files onto mirror | both `alpha.txt` and `beta.txt` arrived in `/sdcard/Download` |
| Cancel transfer | 8 GiB random file, Cancel at 0% | partial file was 30,343,165 bytes; after Cancel the transfer row cleared and `/sdcard/Download/cancel8.bin` no longer exists |
| Media key | Tools → Play / Pause | `MediaSessionService` dispatched to the active session |
| Clipboard host → phone | Tools → Send host clipboard with synthetic token | server logs `Device clipboard set` |
| Clipboard phone → host | Tools → Pull from phone | no message; platform restriction (see below) |
| Absolute volume | slider / `cmd media_session volume --set` | phone refuses the change; UI reports it |
| Audio path | monitor of default sink while playing a 440 Hz phone tone | `peak=10000 rms=7021.2 zero=1.55% clipped=0.00% dominant Hz 440`, `sinks=1` |
| Audio Phone/Laptop toggles | three cycles, monitor capture | RMS `0.0 → 6959.2 → 0.0 → 6959.4 → 0.0 → 6959.1`; no reconnect or `audio_start` repeat |
| Audio subjective latency | human listening | **NOT TESTED** — only objective capture evidence is available |
| Live profile switch while streaming | change selector mid-session | **PARTIAL** — one attempt logged `Control channel closed by device`; manual restart recovered; clean live switch not re-verified |
| Wireless | phone hotspot + one USB pass | ✅ tested: 89+ fps over TCP, audio, clipboard, screenshot, file push; USB↔Wi-Fi switching and saved-host reconnect verified |
| Other host resolutions / aspect ratios | — | **NOT TESTED** — layout is proportional and scrollable; verified only at 1920×1080 and the 900×560 logical minimum |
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
`KEYCODE_VOLUME_DOWN` is skipped when nothing is playing:

```
MediaSessionService: Nothing is playing on the music stream. Skipping volume event
```

The app injects volume key events (the same path as the hardware buttons) and
then verifies the result. If the level did not change it sets `volumeLocked`,
restores the real value, and shows a warning. No bypass is attempted.

### Audio latency

The 8192-byte callback buffer removed the startup popping heard with smaller
buffers and the objective tone remains clean. The assistant cannot hear the
speakers, so any final judgement about perceived delay is explicitly
**NOT TESTED**.

## Regression checklist before a release

1. `make` in `build/` and `tests/`.
2. `./controlchannel_test` passes.
3. USB session: video, keyboard, mouse, nav/volume/power keys.
4. Replug the cable while streaming: session recovers.
5. Screenshot, multi-file push, and cancel a large push to a clean phone.
6. Host clipboard send with a synthetic token; note phone clipboard restriction.
7. Verify ◐ keeps the laptop mirror on and ◑ restores both displays.
8. Verify ⧉ hides all phone content locally and restores it from the same
   button.
9. Verify compact panel, hidden panel, and hidden gutter controls persist, at
   both full size and the 900×560 minimum window.
10. Quit the app: no `adb server` process, no stale `adb forward` entries
    (`adb forward --list`), phone screen still on.
