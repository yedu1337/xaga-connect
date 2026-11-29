#!/bin/bash
# build.sh — Build Xaga Connect
# Usage: ./build.sh [clean]

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$SCRIPT_DIR/build"

# Check for required tools
check_tool() {
    if ! command -v "$1" &>/dev/null; then
        echo "ERROR: $1 not found. $2"
        exit 1
    fi
}

check_tool "qmake6" "Install Qt 6 development packages (qt6-base, qt6-declarative)."
check_tool "make" "Install build-essential or base-devel."
check_tool "g++" "Install a C++ compiler."
check_tool "pkg-config" "Install pkg-config."

# Check for FFmpeg
if ! pkg-config --exists libavcodec libavutil libswscale 2>/dev/null; then
    echo "ERROR: FFmpeg development libraries not found."
    echo "  Arch:   sudo pacman -S ffmpeg"
    echo "  Fedora: sudo dnf install ffmpeg-devel"
    echo "  Debian: sudo apt install libavcodec-dev libavutil-dev libswscale-dev"
    exit 1
fi

# Check for Qt modules
if ! pkg-config --exists Qt6Core Qt6Quick Qt6Network 2>/dev/null; then
    echo "WARNING: Qt6 pkg-config files not found. Build may fail."
    echo "  Arch:   sudo pacman -S qt6-base qt6-declarative qt6-quickcontrols2"
    echo "  Fedora: sudo dnf install qt6-qtbase-devel qt6-qtdeclarative-devel"
    echo "  Debian: sudo apt install qt6-base-dev qt6-declarative-dev"
fi

# Clean if requested
if [ "$1" = "clean" ]; then
    echo "Cleaning build directory..."
    rm -rf "$BUILD_DIR"
fi

# Create build directory
mkdir -p "$BUILD_DIR"
cd "$BUILD_DIR"

# Configure
echo "Configuring with qmake6..."
qmake6 "$SCRIPT_DIR/xaga-connect.pro"

# Build
echo "Building with $(nproc) cores..."
make -j"$(nproc)"

echo ""
echo "Build successful!"
echo "Binary: $BUILD_DIR/xaga-connect"
echo ""
echo "To install: ./install.sh"
echo "To run:     $BUILD_DIR/xaga-connect"