# Troubleshooting

## The device shows up but the app says "No device"

```sh
adb devices -l
```

- `unauthorized`: unlock the phone and accept the RSA prompt. If no prompt
  appears, revoke USB debugging authorizations on the phone and replug.
- `offline`: `adb kill-server && adb start-server`.
- `no permissions`: the udev rules are missing. Install `android-udev` (Arch),
  reload udev, and replug.
- Empty list: try another cable. Many USB-C cables are charge-only.

## "Could not connect to the scrcpy server socket"

The server process died before accepting both sockets. Check the server output
in the terminal (it is prefixed with `[server-out]`).

- **`ClassNotFoundException`** — the jar is missing. `/data/local/tmp` is
  cleaned by some ROMs. The app re-pushes it on every connect; if the push
  fails, check free space with `adb shell df -h /data`.
- **`Aborted`** with no message — the server version does not match. This client
  is pinned to scrcpy **5.0.1**. Install a matching `scrcpy` package.
- **Port already in use** — a previous session leaked. `adb forward --list`
  shows stale forwards; remove them with
  `adb forward --remove tcp:<port>`.

## Video is black but the session says streaming

- The phone screen may be off. Press the power button or use the toolbar's
  power button.
- Check the decode log for `no frame` or `decode error`.
- Try a different quality profile (Settings → Quality). A very high bitrate on
  a congested USB hub can starve the encoder.

## Input does not reach the phone

- Click once inside the video area to give it focus.
- On Wayland, global shortcuts are handled by the compositor; keys like
  `Super` may never reach the app. Use the on-screen toolbar for Home/Back/
  Recents.
- Text injection requires the phone to have a focused text field.

## Clipboard

**Host → phone works, phone → host does not.**

Android restricts clipboard reads to the foreground app (and IME). The scrcpy
server runs as the shell user, so on many Android 13+ builds
`getPrimaryClip` returns null and nothing is sent. This is a platform
restriction, not a bug in Xaga Connect. The app shows "No clipboard received"
after a short timeout.

**Host → phone does nothing.** Make sure the host clipboard is not empty and
the session is streaming. The server logs `Device clipboard set` on success.

## Volume slider snaps back

Android 17 on the target ROM refuses volume changes from the shell user:

```
AS.HardeningEnforcer: AudioHardening volume control ... would be ignored
for com.android.server.media (2000)
```

The app verifies the change and shows a warning instead of pretending it
worked. Use the phone's volume keys. On ROMs without this hardening the slider
works normally.

If nothing is playing, Android also skips volume key events
(`Nothing is playing on the music stream`). Start playback and try again.

## "Screenshot failed"

`adb exec-out screencap -p` can fail if the device is busy or the path is not
writable. Pick a directory you own; the file dialog defaults to `~/Pictures`.

## Wireless mode does not connect

- `adb tcpip 5555` requires a USB connection at the moment it runs.
- The phone and host must be on the same subnet. Guest Wi-Fi and client
  isolation block the connection.
- Check the phone's IP: `adb shell ip -4 addr show ap0` or via the
  app — it reads all non-loopback IPv4 interfaces and picks the address in
  the host's subnet.
- The host is remembered (`connection/wirelessHost`) and auto-reconnects
  on app start or Wi-Fi hiccup; a manual `ip:5555` address can also be
  typed in the Device page (WIRELESS ADB card).
- Revert with `adb usb` if you need the cable back.

## The window is empty or QML errors appear

QML files are compiled into the binary. A stale binary after editing QML means
`make` was not run. Run `make` in `build/` and restart.

## The app crashes on startup

Check `coredumpctl info` (systemd) or run with `QT_FORCE_STDERR_LOGGING=1`.
A crash in `QSGSoftwareRenderableNode` means the software renderer was forced
(`QT_QUICK_BACKEND=software`); run on the real Wayland/X11 session instead.

## Phone screen toggle does not work

The toggle uses scrcpy's `SET_DISPLAY_POWER` control message. It changes the
physical panel power mode while keeping Android awake, so the mirror and the
control channel (touch and keyboard) remain usable with the panel completely
off. This was verified on the Android 17 / Infinity-X test device; it needs no
root access or system changes.

- Check the real panel power, not just `dumpsys display` (its logical state can
  remain ON):
  `adb shell dumpsys SurfaceFlinger | grep -E 'powerMode='`.
  The HWC display should read `Off` while the scrcpy virtual display reads `On`.
- Do not enable scrcpy's `stay_awake` (`-w`, server `stay_awake=true`) on this
  path. It sets `stay_on_while_plugged_in`; on the test ROM that left touch
  events undelivered while the panel was off.
- If the panel does not turn off at all, the ROM may ignore
  `SurfaceControl.setDisplayPowerMode`; scrcpy's message is the supported path
  and still needs no root.
- **⧉ (pause casting)** is a local privacy switch, not a source-level stream
  stop. Stock scrcpy has no pause message, so incoming frames are discarded
  before decode. The phone itself stays awake and the ADB link stays open.

```sh
adb forward --list
adb forward --remove-all
adb shell rm -f /data/local/tmp/scrcpy-server.jar
adb usb           # leave TCP mode
```

## Audio forwarding does not work

Audio forwarding uses scrcpy's audio capture and Qt Multimedia's QAudioSink.

- Verify your Qt Multimedia installation: `pkg-config --exists Qt6Multimedia && echo OK`
- Check if the audio output device supports 48kHz stereo PCM.
- Some Android ROMs may block audio capture. Check the server log for
  audio-related errors.
- Switching between Laptop and Phone modes requires a session restart.
- If audio stutters, try reducing the video quality profile.
