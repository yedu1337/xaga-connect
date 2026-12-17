# Security

## Threat model

Xaga Connect is a **local** control tool. It assumes:

- The host is a machine the user controls.
- The phone is connected by a cable the user owns, or by a Wi-Fi network the
  user trusts.
- Anyone with physical access to the host or the unlocked phone can already
  control both.

It does **not** protect against a compromised host, a malicious USB device, or
an attacker who can run `adb` on the same machine. ADB itself is the trust
boundary.

## What the app does not do

- No network listeners. The only sockets are outgoing `adb` tunnels to
  `127.0.0.1`.
- No cloud, telemetry, analytics, crash reporting or update checks.
- No accounts, pairing servers, or keys stored outside the normal ADB
  authorisation.
- No root. Nothing calls `su`; the server runs as uid 2000.
- No modification of the phone: no partitions, bootloader, SELinux, kernel,
  Magisk modules, or Play Integrity state.
- No command execution on the phone beyond the fixed `adb` operations listed in
  `ARCHITECTURE.md`.

## Data that never leaves the machine

The repository must never contain a device serial, IMEI, MAC address, phone
number, account name, Wi-Fi SSID, token, keybox material or raw property dump.
Development notes keep such values in `/tmp`, outside the repository. The UI
displays the device serial because the user needs to distinguish devices, but
it is not logged or persisted.

## Clipboard

- **Host → phone** is explicit: the user presses "Send host clipboard".
- **Phone → host** is explicit: the user presses "Pull from phone". Automatic
  background sync is deliberately disabled so the host clipboard is never
  silently overwritten by whatever the phone copied.
- Clipboard contents are not written to disk or logs. The received text is kept
  in memory for the current session and shown in a read-only field.

## Wireless ADB

`adb tcpip 5555` restarts `adbd` in TCP mode. On the LAN, ADB traffic is
**not encrypted**; anyone who can reach port 5555 and complete the ADB
handshake can control the phone. Therefore:

- The action is behind a modal confirmation dialog that explains the risk.
- It requires an existing USB connection to issue the command.
- The UI never enables it automatically.
- Revert with `adb usb` when finished.
- The host is persisted (`connection/wirelessHost`) and auto-reconnects
  on app start or when the TCP transport drops; the Device page shows a
  manual address field to reconnect to `ip:5555`.

TLS pairing (`adb pair`, mDNS `_adb-tls-pairing._tcp`) is the safer long-term
path and is on the roadmap.

## Input injection

The app can inject arbitrary key events and text into the phone. That is the
point of the tool, but it means a malicious local process that can talk to this
app (or replace its binary) can type into the phone. Run the app from a trusted
build and keep the source reproducible.

## Volume and clipboard restrictions

Android 17 on the target ROM refuses absolute volume changes from the shell user
and restricts clipboard reads. Xaga Connect does not attempt to bypass either
restriction — no root, no `service call` tricks, no reflection into system
services. The UI reports the limitation instead.

## Dependencies

- Qt 6 and FFmpeg are linked from the distribution.
- The on-device component is the **unmodified** scrcpy server jar from the
  distribution's `scrcpy` package (Apache-2.0). Its version is pinned to 5.0.1
  in `src/core/scrcpyserver.cpp`; a mismatched server is rejected by the
  handshake rather than silently misparsed.
- The jar is pushed to `/data/local/tmp` on every session. Verify its origin
  with `pacman -Qkk scrcpy` (Arch) or `rpm -V scrcpy` (Fedora).

## Reporting a vulnerability

Open a private security advisory on the repository, or contact the maintainer
listed in `README.md`. Please include the version, distribution, phone model,
Android version, and reproduction steps. Do not include device identifiers in
public issues.
