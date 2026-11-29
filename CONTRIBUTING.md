# Contributing to Xaga Connect

## Getting Started

1.  **Fork** the repository and clone your fork.
2.  Create a branch: `git checkout -b feature/foo`.
3.  Make your changes. Keep the coding style consistent:
    * C++17, Qt 6, qmake + make.
    * 4-space indentation, 90-column soft limit.
    * No exceptions across Qt boundaries; return `bool` + `QString *err`.
4.  Run the build: `qmake6 && make -j$(nproc)`.
5.  Run the automated test: `cd tests && qmake6 tests.pro && make && ./controlchannel_test`.
6.  Run the app over USB and verify the change works.

## Code Conventions

* Qt naming: `camelCase` methods, `m_` member prefix.
* Every socket read is bounded by a timeout.
* Do **not** add dependencies the distribution cannot provide. The app must
  build from a clean Arch install with the packages listed in
  `INSTALLATION.md`.
* Never log clipboard contents, device serials, or raw property dumps.
* If you add a protocol message, update `ARCHITECTURE.md` and add a unit test
  that checks the produced bytes.

## Adding a Feature

1.  Edit the relevant `.cpp` / `.h` file in `src/core/`.
2.  Expose the new slot / property through `ConnectionManager` if it affects the
    UI.
3.  Add a unit test in `tests/` that checks the produced bytes, not just the UI
    behaviour.
4.  Update `ARCHITECTURE.md` with the protocol details.
5.  Run `make` in `build/` and `tests/` to confirm no regressions.
6.  Commit with a present-tense, imperative subject:
    `"Add clipboard pull confirmation dialog"`.

## Building on a New Distribution

The app requires only:
* `qmake6` (part of `qt6-base`).
* `g++` with C++17 support.
* `pkg-config` for `libavcodec`, `libavutil`, `libswscale`.
* `adb` and `scrcpy` (for the server jar).

If any of these are missing, install the distribution's dev packages and
re-run `qmake6 ../xaga-connect.pro`.

## Testing Checklist

Before a commit or PR, confirm:
1. `make` in `build/` and `tests/` produces zero errors / warnings.
2. `./controlchannel_test` exits 0.
3. An end-to-end USB session: video, keyboard, mouse, nav keys, battery,
   screenshot, file push.
4. Replug the cable while streaming: the session recovers.
5. `adb forward --list` shows no stale entries after quit.
6. No device identifiers or clipboard text appear in git‑diff output.

## License

This project is GPL-3.0-or-later. See `LICENSE` for full text.
