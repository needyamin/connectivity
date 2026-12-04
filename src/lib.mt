// lib.mt — Public facade for the Spid3r Connectivity package.
//
// One API, three desktop backends. Consumers import only this module:
//
//   import "connectivity/lib" as conn;
//
// The correct backend is selected at runtime from detect.os_name().

import "detect" as detect;
import "model" as model;
import "backend_win" as win;
import "backend_linux" as linux;
import "backend_macos" as macos;

public const VERSION: string = "0.1.0";

/// Host OS name: "windows", "linux" or "macos".
public fn os_name() -> string {
    return detect.os_name();
}

public fn is_windows() -> bool {
    return detect.is_windows();
}

public fn is_linux() -> bool {
    return detect.is_linux();
}

public fn is_macos() -> bool {
    return detect.is_macos();
}

/// Logical backend name used by this host.
public fn backend_name() -> string {
    let os = detect.os_name();
    if os == "windows" {
        return "backend_win";
    }
    if os == "macos" {
        return "backend_macos";
    }
    return "backend_linux";
}

/// Resolve a logical tool name. Environment overrides win, then PATH.
public fn resolve_binary(kind: string) -> string {
    return detect.resolve_binary(kind);
}

public fn binary_exists(kind: string) -> bool {
    return detect.binary_exists(kind);
}

/// Run an arbitrary installed binary directly with an argument list.
public fn run_raw(bin: string, argv: list) {
    return detect.run(bin, argv);
}

/// Report which capability groups have a usable tool on this machine.
public fn capabilities() {
    return detect.capabilities();
}

/// Capabilities plus every resolved tool path and missing-tool list.
public fn probe() {
    return detect.probe();
}

// ---------------------------------------------------------------------------
// Wi-Fi
// ---------------------------------------------------------------------------

public fn wifi_status() {
    let os = detect.os_name();
    if os == "windows" {
        return win.wifi_status();
    }
    if os == "macos" {
        return macos.wifi_status();
    }
    if os == "linux" {
        return linux.wifi_status();
    }
    return model.unsupported("wifi_status", "Unknown host OS: " + os);
}

public fn wifi_list() {
    let os = detect.os_name();
    if os == "windows" {
        return win.wifi_list();
    }
    if os == "macos" {
        return macos.wifi_list();
    }
    if os == "linux" {
        return linux.wifi_list();
    }
    return model.unsupported("wifi_list", "Unknown host OS: " + os);
}

public fn wifi_connect(ssid: string, pass: string = "") {
    let os = detect.os_name();
    if os == "windows" {
        return win.wifi_connect(ssid, pass);
    }
    if os == "macos" {
        return macos.wifi_connect(ssid, pass);
    }
    if os == "linux" {
        return linux.wifi_connect(ssid, pass);
    }
    return model.unsupported("wifi_connect", "Unknown host OS: " + os);
}

public fn wifi_disconnect(target: string = "") {
    let os = detect.os_name();
    if os == "windows" {
        return win.wifi_disconnect(target);
    }
    if os == "macos" {
        return macos.wifi_disconnect(target);
    }
    if os == "linux" {
        return linux.wifi_disconnect(target);
    }
    return model.unsupported("wifi_disconnect", "Unknown host OS: " + os);
}

// ---------------------------------------------------------------------------
// Bluetooth
// ---------------------------------------------------------------------------

public fn bt_status() {
    let os = detect.os_name();
    if os == "windows" {
        return win.bt_status();
    }
    if os == "macos" {
        return macos.bt_status();
    }
    if os == "linux" {
        return linux.bt_status();
    }
    return model.unsupported("bt_status", "Unknown host OS: " + os);
}

public fn bt_list() {
    let os = detect.os_name();
    if os == "windows" {
        return win.bt_list();
    }
    if os == "macos" {
        return macos.bt_list();
    }
    if os == "linux" {
        return linux.bt_list();
    }
    return model.unsupported("bt_list", "Unknown host OS: " + os);
}

public fn bt_set_power(on: bool) {
    let os = detect.os_name();
    if os == "windows" {
        return win.bt_set_power(on);
    }
    if os == "macos" {
        return macos.bt_set_power(on);
    }
    if os == "linux" {
        return linux.bt_set_power(on);
    }
    return model.unsupported("bt_set_power", "Unknown host OS: " + os);
}

// ---------------------------------------------------------------------------
// Board, sensors and interfaces
// ---------------------------------------------------------------------------

public fn board_info() {
    let os = detect.os_name();
    if os == "windows" {
        return win.board_info();
    }
    if os == "macos" {
        return macos.board_info();
    }
    if os == "linux" {
        return linux.board_info();
    }
    return model.unsupported("board_info", "Unknown host OS: " + os);
}

public fn sensors_read() {
    let os = detect.os_name();
    if os == "windows" {
        return win.sensors_read();
    }
    if os == "macos" {
        return macos.sensors_read();
    }
    if os == "linux" {
        return linux.sensors_read();
    }
    return model.unsupported("sensors_read", "Unknown host OS: " + os);
}

public fn interfaces() {
    let os = detect.os_name();
    if os == "windows" {
        return win.interfaces();
    }
    if os == "macos" {
        return macos.interfaces();
    }
    if os == "linux" {
        return linux.interfaces();
    }
    return model.unsupported("interfaces", "Unknown host OS: " + os);
}
