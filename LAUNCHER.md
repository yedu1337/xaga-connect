# Launching Xaga Connect

## From the Application Launcher

Xaga Connect is integrated into the Omarchy application launcher. After installation:

1. Open the application launcher (Super key or your preferred method).
2. Type **"Xaga Connect"**.
3. Select the Xaga Connect entry.
4. The application will launch directly without opening a terminal.

The desktop entry is located at:
```
~/.local/share/applications/xaga-connect.desktop
```

The icon is stored at:
```
~/.local/share/icons/hicolor/256x256/apps/xaga-connect.png
```

## Rebuilding After Source Changes

After modifying source code:

```bash
cd /home/yedu/Work/xaga-connect
mkdir -p build && cd build
qmake6 ../xaga-connect.pro
make -j$(nproc)
```

The desktop entry points to `build/xaga-connect`, so no launcher update is needed after rebuilding.

## Updating the Launcher

If you move the project directory:

1. Update the `Exec=` and `Path=` lines in `~/.local/share/applications/xaga-connect.desktop` to the new location.
2. Run `update-desktop-database ~/.local/share/applications/` to refresh the launcher cache.
3. If the icon doesn't update, run `gtk-update-icon-cache ~/.local/share/icons/hicolor/` (if available).

## Verifying the Installation

```bash
# Validate the desktop entry
desktop-file-validate ~/.local/share/applications/xaga-connect.desktop

# Check the desktop database
update-desktop-database ~/.local/share/applications/

# Test launching via the desktop entry
gtk-launch xaga-connect
```

## Uninstalling the Launcher

```bash
rm ~/.local/share/applications/xaga-connect.desktop
rm ~/.local/share/icons/hicolor/256x256/apps/xaga-connect.png
update-desktop-database ~/.local/share/applications/
```
