#!/bin/bash
# uninstall.sh — Uninstall Xaga Connect (user-level)
# Usage: ./uninstall.sh

set -e

INSTALL_BIN="$HOME/.local/bin"
INSTALL_APPS="$HOME/.local/share/applications"
INSTALL_ICONS="$HOME/.local/share/icons/hicolor/256x256/apps"

echo "Uninstalling Xaga Connect..."

# Remove binary
if [ -f "$INSTALL_BIN/xaga-connect" ]; then
    echo "  Removing binary: $INSTALL_BIN/xaga-connect"
    rm -f "$INSTALL_BIN/xaga-connect"
else
    echo "  Binary not found (already removed?)"
fi

# Remove desktop entry
if [ -f "$INSTALL_APPS/xaga-connect.desktop" ]; then
    echo "  Removing desktop entry: $INSTALL_APPS/xaga-connect.desktop"
    rm -f "$INSTALL_APPS/xaga-connect.desktop"
else
    echo "  Desktop entry not found (already removed?)"
fi

# Remove icon
if [ -f "$INSTALL_ICONS/xaga-connect.png" ]; then
    echo "  Removing icon: $INSTALL_ICONS/xaga-connect.png"
    rm -f "$INSTALL_ICONS/xaga-connect.png"
else
    echo "  Icon not found (already removed?)"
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
echo "Uninstallation complete."
echo ""
echo "Note: User configuration (settings, preferences) is preserved."
echo "  Config location: ~/.config/Xaga Connect/"
echo "  To remove config: rm -rf ~/.config/Xaga\\ Connect/"
echo ""
echo "The source code and build directory were not removed."