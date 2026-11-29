#!/bin/bash
# install.sh — Install Xaga Connect (user-level)
# Usage: ./install.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$SCRIPT_DIR/build"
BINARY="$BUILD_DIR/xaga-connect"

# Check if binary exists
if [ ! -f "$BINARY" ]; then
    echo "Binary not found. Building first..."
    "$SCRIPT_DIR/build.sh"
fi

# Determine installation locations
INSTALL_BIN="$HOME/.local/bin"
INSTALL_APPS="$HOME/.local/share/applications"
INSTALL_ICONS="$HOME/.local/share/icons/hicolor/256x256/apps"

echo "Installing Xaga Connect to user-level directories..."

# Create directories
mkdir -p "$INSTALL_BIN"
mkdir -p "$INSTALL_APPS"
mkdir -p "$INSTALL_ICONS"

# Install binary
echo "  Installing binary to $INSTALL_BIN/xaga-connect..."
cp "$BINARY" "$INSTALL_BIN/xaga-connect"
chmod +x "$INSTALL_BIN/xaga-connect"

# Install desktop entry
echo "  Installing desktop entry..."
cat > "$INSTALL_APPS/xaga-connect.desktop" << DESKTOP_EOF
[Desktop Entry]
Type=Application
Name=Xaga Connect
GenericName=Android Screen Mirror
Comment=Connect, control, and mirror your Android device from Linux
Exec=$INSTALL_BIN/xaga-connect
Path=$SCRIPT_DIR
Icon=xaga-connect
Terminal=false
Categories=Utility;
Keywords=android;adb;scrcpy;mirror;remote;phone;
StartupWMClass=xaga-connect
StartupNotify=true
DESKTOP_EOF

# Install icon
if [ -f "$SCRIPT_DIR/icons/xaga-connect.png" ]; then
    echo "  Installing icon..."
    cp "$SCRIPT_DIR/icons/xaga-connect.png" "$INSTALL_ICONS/xaga-connect.png"
else
    echo "  Warning: Icon not found at $SCRIPT_DIR/icons/xaga-connect.png"
    echo "  The application will use a default system icon."
fi

# Update desktop database
if command -v update-desktop-database &>/dev/null; then
    update-desktop-database "$HOME/.local/share/applications/" 2>/dev/null || true
fi

# Update icon cache
if command -v gtk-update-icon-cache &>/dev/null; then
    gtk-update-icon-cache -f -t "$HOME/.local/share/icons/hicolor/" 2>/dev/null || true
fi

echo ""
echo "Installation complete!"
echo ""
echo "  Binary:  $INSTALL_BIN/xaga-connect"
echo "  Desktop: $INSTALL_APPS/xaga-connect.desktop"
echo "  Icon:    $INSTALL_ICONS/xaga-connect.png"
echo ""
echo "You can now launch Xaga Connect from your application menu."
echo "Search for 'Xaga Connect' in your launcher."
echo ""
echo "To uninstall: ./uninstall.sh"