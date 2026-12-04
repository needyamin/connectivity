// backend_win.mt — Windows command specs for the Connectivity package.
//
// Every call uses detect.run(), which executes a binary directly. No shell is
// started and no command string is built from unvalidated user input.

import "detect" as detect;
import "model" as model;

fn parse_wifi_status(text: string) -> map {
    let out = map();
    out.set("ssid", model.labelled(text, "SSID"));
    out.set("signal", model.labelled(text, "Signal"));
    out.set("state", model.labelled(text, "State"));
    out.set("mode", model.labelled(text, "Mode"));
    out.set("channel", model.labelled(text, "Channel"));
    out.set("profile", model.labelled(text, "Profile"));
    return out;
}

fn parse_wifi_list(text: string) -> list {
    let rows = list();
    let cur = map();
    let open = false;
    for line in model.text_lines(text) {
        let low = string(line).lower();
        if low.starts_with("ssid ") {
            if open {
                rows.push(cur);
            }
            cur = map(
                "ssid", model.kv_value(line),
                "signal", "",
                "authentication", "",
                "bssid", ""
            );
            open = true;
        } elif low.starts_with("signal") and open {
            cur.set("signal", model.kv_value(line));
        } elif low.starts_with("authentication") and open {
            cur.set("authentication", model.kv_value(line));
        } elif low.starts_with("bssid ") and open {
            cur.set("bssid", model.kv_value(line));
            rows.push(cur);
            cur = map();
            open = false;
        }
    }
    if open {
        rows.push(cur);
    }
    return rows;
}

fn parse_interfaces(text: string) -> list {
    let rows = list();
    for line in model.text_lines(text) {
        let ws = model.words(line);
        if len(ws) >= 4 and (ws[0] == "Enabled" or ws[0] == "Disabled") {
            rows.push(map("admin", ws[0], "state", ws[1], "type", ws[2], "name", ws[3]));
        }
    }
    return rows;
}

fn ps_json(cmd: string) {
    return detect.run("powershell", list("-NoProfile", "-NonInteractive", "-Command", cmd));
}

/// Current Wi-Fi association from `netsh wlan show interfaces`.
public fn wifi_status() {
    if not detect.binary_exists("netsh") {
        return model.unsupported("wifi_status", "netsh is not available on this host.");
    }
    let res = detect.run("netsh", list("wlan", "show", "interfaces"));
    if model.is_fail(res) {
        return res;
    }
    return model.cmd_payload("windows", res, parse_wifi_status(string(res.unwrap()["stdout"])));
}

/// Nearby access points from `netsh wlan show networks mode=bssid`.
public fn wifi_list() {
    if not detect.binary_exists("netsh") {
        return model.unsupported("wifi_list", "netsh is not available on this host.");
    }
    let res = detect.run("netsh", list("wlan", "show", "networks", "mode=bssid"));
    if model.is_fail(res) {
        return res;
    }
    return model.cmd_payload("windows", res, map("networks", parse_wifi_list(string(res.unwrap()["stdout"]))));
}

/// Connect to a saved WLAN profile. Windows does not accept a one-off password
/// through netsh, so pass must be empty; an actionable error is returned otherwise.
public fn wifi_connect(ssid: string, pass: string = "") {
    if not model.safe_token(ssid) {
        return err("Invalid SSID: use 1-64 safe characters without shell or quote characters.");
    }
    if not model.safe_secret(pass) {
        return err("Invalid password: too long or contains unsupported characters.");
    }
    if len(pass) > 0 {
        return err("Windows requires a saved WLAN profile for password auth. Create the profile first, then call wifi_connect(ssid, \"\").");
    }
    if not detect.binary_exists("netsh") {
        return model.unsupported("wifi_connect", "netsh is not available on this host.");
    }
    let res = detect.run("netsh", list("wlan", "connect", "name=" + ssid));
    return model.cmd_payload("windows", res, map("ssid", ssid, "mode", "saved-profile"));
}

/// Disconnect the active Wi-Fi interface. target is accepted for API symmetry.
public fn wifi_disconnect(target: string = "") {
    if len(target) > 0 and not model.safe_token(target) {
        return err("Invalid target: use safe characters only.");
    }
    if not detect.binary_exists("netsh") {
        return model.unsupported("wifi_disconnect", "netsh is not available on this host.");
    }
    let res = detect.run("netsh", list("wlan", "disconnect"));
    return model.cmd_payload("windows", res, map("target", target));
}

fn parse_bt(text: string) -> list {
    let t = string(text).trim();
    if len(t) == 0 {
        return list();
    }
    try {
        return json_parse(t);
    } catch (_e) {
        return list();
    }
}

fn bt_command() -> string {
    return "Get-PnpDevice -Class Bluetooth -ErrorAction SilentlyContinue | "
        + "Select-Object FriendlyName,Status,InstanceId | ConvertTo-Json -Compress";
}

/// Bluetooth adapter/device state from PnP.
public fn bt_status() {
    let res = ps_json(bt_command());
    if model.is_fail(res) {
        return res;
    }
    return model.cmd_payload("windows", res, map("devices", parse_bt(string(res.unwrap()["stdout"]))));
}

/// Bluetooth devices known to Windows PnP.
public fn bt_list() {
    let res = ps_json(bt_command());
    if model.is_fail(res) {
        return res;
    }
    return model.cmd_payload("windows", res, map("devices", parse_bt(string(res.unwrap()["stdout"]))));
}

/// Windows does not expose a supported direct radio power toggle to packages.
public fn bt_set_power(on: bool) {
    return model.unsupported("bt_set_power(" + string(on) + ")", "Use Windows Settings > Bluetooth. Package-level radio power control is not supported.");
}

/// Board and system identity from `systeminfo`.
public fn board_info() {
    if not detect.binary_exists("systeminfo") {
        return model.unsupported("board_info", "systeminfo is not available on this host.");
    }
    let res = detect.run("systeminfo", list());
    if model.is_fail(res) {
        return res;
    }
    let text = string(res.unwrap()["stdout"]);
    let out = map(
        "hostname", model.labelled(text, "Host Name"),
        "os_name", model.labelled(text, "OS Name"),
        "os_version", model.labelled(text, "OS Version"),
        "architecture", model.labelled(text, "System Type"),
        "manufacturer", model.labelled(text, "System Manufacturer"),
        "model", model.labelled(text, "System Model"),
        "memory", model.labelled(text, "Total Physical Memory")
    );
    return model.cmd_payload("windows", res, out);
}

/// Temperature probes exposed through CIM. Many Windows machines return none.
public fn sensors_read() {
    let cmd = "Get-CimInstance Win32_TemperatureProbe -ErrorAction SilentlyContinue | "
        + "Select-Object Name,CurrentTemperature | ConvertTo-Json -Compress";
    let res = ps_json(cmd);
    if model.is_fail(res) {
        return res;
    }
    return model.payload("windows", res, map("probes", parse_bt(string(res.unwrap()["stdout"]))));
}

/// Network interfaces from `netsh interface show interface`.
public fn interfaces() {
    if not detect.binary_exists("netsh") {
        return model.unsupported("interfaces", "netsh is not available on this host.");
    }
    let res = detect.run("netsh", list("interface", "show", "interface"));
    if model.is_fail(res) {
        return res;
    }
    return model.cmd_payload("windows", res, map("interfaces", parse_interfaces(string(res.unwrap()["stdout"]))));
}
