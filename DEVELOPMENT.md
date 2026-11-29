# Development

## Toolchain

- C++17, Qt 6.5+ (developed on 6.12), qmake + make.
- FFmpeg development headers for `libavcodec`, `libavutil`, `libswscale`.
- `adb` and the `scrcpy` package on the host for manual testing.

CMake is intentionally not required: the target machine does not have it, and a
single `.pro` file keeps the build reproducible with the distribution's tools.

## Build

```sh
mkdir -p build && cd build
qmake6 ../xaga-connect.pro
make -j"$(nproc)"
```

Incremental builds are just `make`. QML files are compiled into the binary
through `resources.qrc`, so a QML edit needs a `make` (it is fast — only the
resource object is rebuilt).

## Run with diagnostics

Qt logs go to the journal by default on this system. To force stderr:

```sh
QT_FORCE_STDERR_LOGGING=1 ./build/xaga-connect
```

The app prints `[state]`, `[video]`, `[stats]`, `[clipboard]` and server log
lines. To exercise the control path without touching the UI:

```sh
XAGA_SELFTEST=1 QT_FORCE_STDERR_LOGGING=1 ./build/xaga-connect
```

That sends `KEYCODE_WAKEUP`, sets the clipboard, requests it back, writes a
screenshot to `/tmp/opencode/xaga-shot.png` and pushes
`/tmp/opencode/xaga-send-test.txt` to the phone.

## Project layout

See [ARCHITECTURE.md](ARCHITECTURE.md). In short:

- `src/core/` — protocol and session logic, no QML.
- `src/ui/` — the `QQuickItem` that paints frames.
- `qml/` — views; `Theme.qml` is a singleton declared in `qml/qmldir`.
- `tests/` — a standalone qmake project for unit tests.

## Conventions

- Qt naming (`camelCase` methods, `m_` members), 4-space indent, 90-column
  soft limit.
- No exceptions across Qt boundaries; failures are returned as `bool` + a
  `QString *err`.
- Every socket read is bounded by a timeout.
- Do not add a dependency that the distribution cannot provide. The app must
  build from a clean Arch install with the packages listed in
  `INSTALLATION.md`.
- Never log clipboard contents, serials, or property dumps.

## Adding a protocol message

1. Check the authoritative layout in scrcpy's `app/src/control_msg.h` and
   `control_msg.c` for the version pinned in `scrcpyserver.cpp`.
2. Add the serializer to `ControlChannel` with the exact byte count in a
   comment.
3. Expose it through `ConnectionManager` (a slot or `Q_INVOKABLE`).
4. Add a unit test that checks the produced bytes, not just the UI behaviour.
5. Update `ARCHITECTURE.md` and `TESTING.md`.

## Adding a UI panel

1. Put the view in `qml/` and register it in `resources.qrc`.
2. Read state from the `backend` context property; do not create a second
   connection manager.
3. Keep destructive or security-relevant actions behind a confirmation dialog
   (see "Enable wireless ADB" in `DevicePage.qml`).
4. Check the layout at 900×560 (minimum window size) and with the sidebar
   hidden.

## Debugging the decoder

Heap corruption in the swscale path was found with AddressSanitizer:

```sh
mkdir build-asan && cd build-asan
qmake6 ../xaga-connect.pro \
    "QMAKE_CXXFLAGS+=-fsanitize=address -fno-omit-frame-pointer -g" \
    "QMAKE_LFLAGS+=-fsanitize=address"
make -j"$(nproc)"
ASAN_OPTIONS=detect_leaks=0 ./xaga-connect
```

The destination buffer must come from `av_image_alloc` with 32-byte alignment;
do not hand swscale a packed `QImage` buffer.

## Committing

- Keep secrets and device identifiers out of commits. The repository has no
  fixtures containing serials.
- Run the unit test and a manual USB session before pushing.
- Use present-tense, imperative commit subjects ("Add clipboard pull button").
