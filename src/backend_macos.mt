// backend_macos.mt — macOS command specs for the Connectivity package.
//
// Wi-Fi uses networksetup/airport, Bluetooth and board identity use
// system_profiler, and blueutil is used only when the user already has it.

import "detect" as detect;
import "model" as model;

fn wifi_device() -> string {
    let set = env("SPID3R_CONN_WIFI_DEVICE");
    if set.is_some() {
        let d = string(set.unwrap()).trim();
        if len(d) > 0 {
            return d;
        }
    }
    return "en0";
}

fn parse_airport(text: string) -> list {
    let rows = list();
    for line in model.text_lines(text) {
        let ws = model.words(line);
        if len(ws) >= 4 and string(ws[2]).contains("-") {
            let sec = "";
            if len(ws) >= 6 {
                sec = string(ws[len(ws) - 1]);
            }
            rows.push(map(
                "ssid", ws[0],
                "bssid", ws[1],
                "rssi", ws[2],
                "channel", ws[3],
                "security", sec
            ));
        }
    }
    return rows;
}

fn parse_system_profiler_names(text: string) -> list {
    let names = list();
    for line in model.text_lines(text) {
        let low = string(line).lower();
        if low.contains("name:") or low.contains("device name:") {
            let v = model.kv_value(line);
            if len(v) > 0 {
                names.push(v);
            }
        }
    }
    return names;
}

fn parse_interfaces(text: string) -> list {
    let rows = list();
    let current = map();
    for line in model.text_lines(text) {
        let low = string(line).lower();
        if low.starts_with("hardware port:") {
            if len(current) > 0 {
                rows.push(current);
            }
            current = map("port", model.kv_value(line), "type", "", "device", "");
        } elif low.starts_with("type:") and len(current) > 0 {
            current.set("type", model.kv_value(line));
        } elif low.starts_with("device:") and len(current) > 0 {
            current.set("device", model.kv_value(line));
        }
    }
    if len(current) > 0 {
        rows.push(current);
    }
    return rows;
}

/// Current Wi-Fi network from networksetup.
public fn wifi_status() {
    if not detect.binary_exists("networksetup") {
        return model.unsupported("wifi_status", "networksetup is not available on this host.");
    }
    let res = detect.run("networksetup", list("-getairportnetwork", wifi_device()));
    if model.is_fail(res) {
        return res;
    }
    let text = string(res.unwrap()["stdout"]);
    let parsed = map("ssid", model.labelled(text, "Current Wi-Fi Network"), "device", wifi_device());
    return model.cmd_payload("macos", res, parsed);
}

/// Nearby access points. Uses airport when present, else system_profiler.
public fn wifi_list() {
    if detect.binary_exists("airport") {
        let res = detect.run("airport", list("-s"));
        if model.is_fail(res) {
            return res;
        }
        return model.cmd_payload("macos", res, map("networks", parse_airport(string(res.unwrap()["stdout"]))));
    }
    if not detect.binary_exists("system_profiler") {
        return model.unsupported("wifi_list", "Install/enable airport or use a macOS host with system_profiler.");
    }
    let res = detect.run("system_profiler", list("SPAirPortDataType"));
    if model.is_fail(res) {
        return res;
    }
    return model.cmd_payload("macos", res, map("networks", parse_system_profiler_names(string(res.unwrap()["stdout"]))));
}

/// Join a Wi-Fi network. A password may be required by the chosen network.
public fn wifi_connect(ssid: string, pass: string = "") {
    if not model.safe_token(ssid) {
        return err("Invalid SSID: use 1-64 safe characters without shell or quote characters.");
    }
    if not model.safe_secret(pass) {
        return err("Invalid password: too long or contains unsupported characters.");
    }
    if not detect.binary_exists("networksetup") {
        return model.unsupported("wifi_connect", "networksetup is not available on this host.");
    }
    let res = detect.run("networksetup", list("-setairportnetwork", wifi_device(), ssid, pass));
    return model.cmd_payload("macos", res, map("ssid", ssid, "device", wifi_device()));
}

/// Remove a saved Wi-Fi network so macOS stops auto-joining it.
public fn wifi_disconnect(target: string) {
    if not model.safe_token(target) {
        return err("Invalid target: use 1-64 safe characters without shell or quote characters.");
    }
    if not detect.binary_exists("networksetup") {
        return model.unsupported("wifi_disconnect", "networksetup is not available on this host.");
    }
    let res = detect.run("networksetup", list("-removeairportnetwork", wifi_device(), target));
    return model.cmd_payload("macos", res, map("target", target, "device", wifi_device()));
}

fn profiler_bluetooth() {
    if not detect.binary_exists("system_profiler") {
        return model.unsupported("bt_status", "system_profiler is not available on this host.");
    }
    return detect.run("system_profiler", list("SPBluetoothDataType"));
}

/// Bluetooth state summary from system_profiler.
public fn bt_status() {
    let res = profiler_bluetooth();
    if model.is_fail(res) {
        return res;
    }
    let text = string(res.unwrap()["stdout"]);
    return model.cmd_payload("macos", res, map(
        "state", model.labelled(text, "State"),
        "names", parse_system_profiler_names(text)
    ));
}

/// Bluetooth devices from system_profiler.
public fn bt_list() {
    let res = profiler_bluetooth();
    if model.is_fail(res) {
        return res;
    }
    return model.cmd_payload("macos", res, map("devices", parse_system_profiler_names(string(res.unwrap()["stdout"]))));
}

/// Toggle Bluetooth with blueutil if the user installed it.
public fn bt_set_power(on: bool) {
    if not detect.binary_exists("blueutil") {
        return model.unsupported("bt_set_power", "Install blueutil (brew install blueutil) or control Bluetooth in System Settings.");
    }
    let state = "0";
    if on {
        state = "1";
    }
    let res = detect.run("blueutil", list("power", state));
    return model.cmd_payload("macos", res, map("powered", on));
}

/// Hardware identity from system_profiler SPHardwareDataType.
public fn board_info() {
    if not detect.binary_exists("system_profiler") {
        return model.unsupported("board_info", "system_profiler is not available on this host.");
    }
    let res = detect.run("system_profiler", list("SPHardwareDataType"));
    if model.is_fail(res) {
        return res;
    }
    let text = string(res.unwrap()["stdout"]);
    return model.cmd_payload("macos", res, map(
        "model_name", model.labelled(text, "Model Name"),
        "model_identifier", model.labelled(text, "Model Identifier"),
        "chip", model.labelled(text, "Chip"),
        "processor", model.labelled(text, "Processor Name"),
        "cores", model.labelled(text, "Total Number of Cores"),
        "memory", model.labelled(text, "Memory"),
        "serial", model.labelled(text, "Serial Number")
    ));
}

/// SMC power/temperature sample. powermetrics normally needs root on macOS.
public fn sensors_read() {
    if not detect.binary_exists("powermetrics") {
        return model.unsupported("sensors_read", "powermetrics is not available or needs root privileges.");
    }
    let res = detect.run("powermetrics", list("--samplers", "smc", "-n1"));
    if model.is_fail(res) {
        return res;
    }
    return model.cmd_payload("macos", res, map("sample", string(res.unwrap()["stdout"])));
}

/// Hardware ports from networksetup.
public fn interfaces() {
    if not detect.binary_exists("networksetup") {
        return model.unsupported("interfaces", "networksetup is not available on this host.");
    }
    let res = detect.run("networksetup", list("-listallhardwareports"));
    if model.is_fail(res) {
        return res;
    }
    return model.cmd_payload("macos", res, map("interfaces", parse_interfaces(string(res.unwrap()["stdout"]))));
}
