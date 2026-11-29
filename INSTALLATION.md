# Installation

## 1. Host packages

### Arch / Omarchy

```sh
sudo pacman -S --needed \
    qt6-base qt6-declarative qt6-quickcontrols2 \
    ffmpeg android-tools android-udev scrcpy
```

`android-udev` installs the udev rules that let a normal user talk to the phone
without `sudo`. Reload them after installation:

```sh
sudo udevadm control --reload-rules
sudo udevadm trigger
```

Then unplug and replug the phone.

### Fedora

```sh
sudo dnf install \
    qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtquickcontrols2-devel \
    ffmpeg-devel android-tools scrcpy
```

Fedora's `android-tools` package ships udev rules as well; if the device shows
as `no permissions`, add your user to the `plugdev` group and re-login:

```sh
sudo usermod -aG plugdev "$USER"
```

> Fedora has not been tested. The build only needs `qmake6`, the Qt 6 Quick and
> Network modules, and the FFmpeg development headers.

## 2. Prepare the phone

1. Settings → About phone → tap "Build number" seven times.
2. Settings → System → Developer options → enable **USB debugging**.
3. Connect the cable. Accept the "Allow USB debugging?" prompt on the phone.
4. Verify:

```sh
adb devices -l
# EMCQT...   device usb:3-2 product:xagain model:22041216I ...
```

The state must be `device`, not `unauthorized` or `offline`.

No app needs to be installed on the phone. No root is required.

## 3. Build

```sh
git clone <your-fork> xaga-connect
cd xaga-connect

mkdir -p build && cd build
qmake6 ../xaga-connect.pro
make -j"$(nproc)"
```

The binary is `build/xaga-connect`.

If `qmake6` is missing, install `qt6-base` (Arch) or `qt6-qtbase-devel`
(Fedora). If `pkg-config` cannot find `libavcodec`, install `ffmpeg`
(Arch) or `ffmpeg-devel` (Fedora).

## 4. Run

```sh
./xaga-connect
```

The app auto-connects to the first ready device. Use the **Device** tab to pick
a transport mode or quality profile, and the **Tools** tab for clipboard, media,
volume, file transfer and screenshots.

## 5. Optional: install system-wide

```sh
sudo install -Dm755 build/xaga-connect /usr/local/bin/xaga-connect
sudo install -Dm644 packaging/xaga-connect.desktop \
    /usr/local/share/applications/xaga-connect.desktop
```

A desktop file is provided under `packaging/`. An Arch `PKGBUILD` and a Flatpak
manifest are on the roadmap; neither is included yet.

## 6. User-level launcher (recommended for development)

Xaga Connect can be launched directly from the Omarchy application launcher
without installing system-wide. See [LAUNCHER.md](LAUNCHER.md) for the full
setup, including:

- Creating `~/.local/share/applications/xaga-connect.desktop`
- Installing the icon to `~/.local/share/icons/hicolor/256x256/apps/`
- Validating with `desktop-file-validate`
- Testing with `gtk-launch xaga-connect`

The desktop entry uses the actual project path and does not require root.

## 6. Uninstall

```sh
rm -f /usr/local/bin/xaga-connect
rm -f /usr/local/share/applications/xaga-connect.desktop
adb shell rm -f /data/local/tmp/scrcpy-server.jar   # optional
```

## 7. Troubleshooting

See [TROUBLESHOOTING.md](TROUBLESHOOTING.md). The most common issues are an
`unauthorized` device, a missing `scrcpy-server`, and Wayland input focus.
