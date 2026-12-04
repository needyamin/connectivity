# Connectivity — build plan

## Goal

One Spid3r package (`connectivity`) that gives developers a single API for device
connectivity and hardware inspection on desktop: Wi-Fi, Bluetooth, network
interfaces, board identity and sensors. Same function names on every OS; the
package selects a backend at runtime.

## Hard scope boundary (read this first)

The registry's `targets` field and the portal filter only know `windows`, `linux`
and `macos`. **iOS and Android are not in this package.**

Reason, verified against the installed toolchain:

- A published package is `.mt` source. On desktop it can call `exec_capture()` to
  run an OS binary directly — `nettools` does this for ping/traceroute and
  `ffmpeg` does it for device enumeration.
- On mobile, Spid3r runs as `spid3r.wasm` inside an AppStudio WebView shell and
  only sees the host-effect bridge (`host_caps` / `has_cap` / `enqueue_effect`).
  There is no process execution and no OS API from a package.
- Even with native host effects, iOS forbids toggling Wi-Fi/Bluetooth radios
  (CoreBluetooth is BLE peripherals only; hotspot config needs an Apple
  entitlement) and Android removed third-party `setWifiEnabled()` in API 29 and
  `BluetoothAdapter.enable()` in API 33. Neither exposes board/fan/voltage data.

Mobile support is a **Phase 3 companion-app project**, not part of v0.1.0.

## Capability matrix (v0.1.0)

| API | Windows | Linux | macOS | Privilege |
| --- | --- | --- | --- | --- |
| `os_name()`, `capabilities()`, `probe()` | yes | yes | yes | none |
| `wifi_status()` | `netsh wlan show interfaces` | `nmcli … device wifi list` | `networksetup -getairportnetwork en0` | none |
| `wifi_list()` | `netsh wlan show networks mode=bssid` | `nmcli … device wifi list` | `airport -s` → `system_profiler` fallback | none |
| `wifi_connect(ssid, pass)` | saved-profile only; one-off password returns an actionable error | `nmcli device wifi connect` | `networksetup -setairportnetwork` | known power user |
| `wifi_disconnect(target)` | `netsh wlan disconnect` | `nmcli con down` | `networksetup -removeairportnetwork` | known power user |
| `bt_status()`, `bt_list()` | `Get-PnpDevice` via PowerShell | `bluetoothctl` | `system_profiler SPBluetoothDataType` | none / BlueZ permission |
| `bt_set_power(on)` | unsupported — returns actionable error | `bluetoothctl power` | `blueutil power` if installed | admin / root |
| `board_info()` | `systeminfo` | `lscpu` + `dmidecode` | `system_profiler SPHardwareDataType` | `dmidecode` needs root |
| `sensors_read()` | `Get-CimInstance` probe, often empty | `sensors -u` (lm-sensors) | `powermetrics` / `ioreg` | root on macOS |
| `interfaces()` | `netsh interface show interface` | `nmcli device` | `networksetup -listallhardwareports` | none |

Missing tools are **never** fatal: `capabilities()` reports what exists, and a
feature whose tool is absent returns `err("… install X / set *_PATH …")`.

## Architecture

```
Connectivity/
├── spider.toml          # registry entry + [bin] sconn
├── icon.png             # raster icon (SVG-sourced, 256x256, <64 KiB)
├── PLAN.md
├── README.md
├── src/
│   ├── lib.mt           # public facade: one API, runtime backend dispatch
│   ├── detect.mt        # OS detection, binary resolution, capability probe
│   ├── model.mt         # shared result helpers, parsers, input validation
│   ├── backend_win.mt   # Windows command specs
│   ├── backend_linux.mt # Linux command specs
│   ├── backend_macos.mt # macOS command specs
│   └── cli.mt           # `sconn` command-line client
└── tests/
    ├── test_model.mt    # pure helper assertions (no hardware needed)
    └── test_probe.mt    # live capability probe smoke test
```

Every backend exports the same function names. `lib.mt` is the only module a
consumer imports.

## API contract

All hardware calls return Spid3r `Result` values whose payload is a `map`:

- `ok(map(...))` — `os`, `tool`, `raw` (captured stdout) and parsed fields
- `err("reason")` — unsupported operation, missing tool, or failed command

Naming is flat (`wifi_status`, `bt_list`, …) because that is the idiom used by
`nettools`; README groups them as namespaces for readability.

## Phases

1. **v0.1.0 (this folder):** desktop read-first toolkit + safe writes behind
   capability checks, unified API, CLI, tests, icon, docs. No publishing yet.
2. **v0.2.0:** structured parsers for more OS versions, fan/voltage where the
   OS exposes them, optional elevation helper with explicit user consent.
3. **v0.3.0:** companion app (Kotlin/Swift) exposing a local authenticated API;
   a Spid3r mobile app calls it through host effects. Separate project.

## Verification

- `spid3r check` on every `src/*.mt` and `tests/*.mt`
- `spid3r test` from the package root
- live smoke test of `sconn os`, `sconn caps`, `sconn probe`, `sconn interfaces`,
  `sconn board`, `sconn wifi list` on the developer's Windows machine
- confirm unsupported calls return clear errors instead of crashing
