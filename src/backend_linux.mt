// backend_linux.mt — Linux command specs for the Connectivity package.
//
// Prefers NetworkManager (nmcli) and BlueZ (bluetoothctl). Optional tools such
// as dmidecode and sensors are additive: their absence never breaks a call.

import "detect" as detect;
import "model" as model;

fn part(p: list, i: int) -> string {
    if len(p) > i {
        return string(p[i]).trim();
    }
    return "";
}

fn parse_nmcli_wifi(text: string) -> list {
    let rows = list();
    for line in model.text_lines(text) {
        let p = string(line).split(":");
        if len(p) < 3 {
            continue;
        }
        rows.push(map(
            "in_use", string(p[0]).trim() == "*",
            "ssid", string(p[1]).trim(),
            "signal", string(p[2]).trim(),
            "security", part(p, 3),
            "channel", part(p, 4)
        ));
    }
    return rows;
}

fn first_active(rows: list) -> map {
    for row in rows {
        if bool(row["in_use"]) {
            return row;
        }
    }
    if len(rows) > 0 {
        return rows[0];
    }
    return map("ssid", "", "signal", "", "security", "", "channel", "");
}

fn parse_interfaces(text: string) -> list {
    let rows = list();
    for line in model.text_lines(text) {
        let p = string(line).split(":");
        if len(p) >= 3 {
            rows.push(map(
                "device", string(p[0]).trim(),
                "type", string(p[1]).trim(),
                "state", string(p[2]).trim(),
                "connection", part(p, 3)
            ));
        }
    }
    return rows;
}

fn parse_bt_devices(text: string) -> list {
    let rows = list();
    for line in model.text_lines(text) {
        let ws = model.words(line);
        if len(ws) >= 3 and ws[0] == "Device" {
            let name = "";
            let i = 2;
            while i < len(ws) {
                if len(name) > 0 {
                    name = name + " ";
                }
                name = name + string(ws[i]);
                i += 1;
            }
            rows.push(map("address", ws[1], "name", name));
        }
    }
    return rows;
}

fn parse_sensors(text: string) -> list {
    let rows = list();
    let current = map();
    for line in model.text_lines(text) {
        if string(line).ends_with(":") {
            if len(current) > 0 {
                rows.push(current);
            }
            current = map("chip", string(line).slice(0, len(line) - 1).trim());
        } elif string(line).contains("_input:") {
            let key = model.kv_value(line);
            current.set("value", key);
        } elif string(line).contains("_label:") {
            current.set("label", model.kv_value(line));
        }
    }
    if len(current) > 0 {
        rows.push(current);
    }
    return rows;
}

/// Current Wi-Fi association from NetworkManager.
public fn wifi_status() {
    if not detect.binary_exists("nmcli") {
        return model.unsupported("wifi_status", "Install NetworkManager/nmcli or set SPID3R_CONN_NMCLI.");
    }
    let res = detect.run("nmcli", list("-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY,CHAN", "device", "wifi", "list"));
    if model.is_fail(res) {
        return res;
    }
    let rows = parse_nmcli_wifi(string(res.unwrap()["stdout"]));
    return model.cmd_payload("linux", res, map("networks", rows, "active", first_active(rows)));
}

/// Nearby access points from NetworkManager.
public fn wifi_list() {
    if not detect.binary_exists("nmcli") {
        return model.unsupported("wifi_list", "Install NetworkManager/nmcli or set SPID3R_CONN_NMCLI.");
    }
    let res = detect.run("nmcli", list("-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY,CHAN", "device", "wifi", "list"));
    if model.is_fail(res) {
        return res;
    }
    return model.cmd_payload("linux", res, map("networks", parse_nmcli_wifi(string(res.unwrap()["stdout"]))));
}

/// Connect to an access point. An empty password uses NetworkManager's saved secret.
public fn wifi_connect(ssid: string, pass: string = "") {
    if not model.safe_token(ssid) {
        return err("Invalid SSID: use 1-64 safe characters without shell or quote characters.");
    }
    if not model.safe_secret(pass) {
        return err("Invalid password: too long or contains unsupported characters.");
    }
    if not detect.binary_exists("nmcli") {
        return model.unsupported("wifi_connect", "Install NetworkManager/nmcli or set SPID3R_CONN_NMCLI.");
    }
    let argv = list("device", "wifi", "connect", ssid);
    if len(pass) > 0 {
        argv.push("password");
        argv.push(pass);
    }
    let res = detect.run("nmcli", argv);
    return model.cmd_payload("linux", res, map("ssid", ssid, "password_used", len(pass) > 0));
}

/// Disconnect a saved NetworkManager connection or SSID.
public fn wifi_disconnect(target: string) {
    if not model.safe_token(target) {
        return err("Invalid target: use 1-64 safe characters without shell or quote characters.");
    }
    if not detect.binary_exists("nmcli") {
        return model.unsupported("wifi_disconnect", "Install NetworkManager/nmcli or set SPID3R_CONN_NMCLI.");
    }
    let res = detect.run("nmcli", list("con", "down", target));
    return model.cmd_payload("linux", res, map("target", target));
}

/// Bluetooth controller state from BlueZ.
public fn bt_status() {
    if not detect.binary_exists("bluetoothctl") {
        return model.unsupported("bt_status", "Install bluez/bluetoothctl or set SPID3R_CONN_BLUETOOTHCTL.");
    }
    let res = detect.run("bluetoothctl", list("show"));
    if model.is_fail(res) {
        return res;
    }
    let powered = model.labelled(string(res.unwrap()["stdout"]), "Powered");
    return model.payload("linux", res, map("powered", powered == "yes", "powered_text", powered));
}

/// Paired/known Bluetooth devices from BlueZ.
public fn bt_list() {
    if not detect.binary_exists("bluetoothctl") {
        return model.unsupported("bt_list", "Install bluez/bluetoothctl or set SPID3R_CONN_BLUETOOTHCTL.");
    }
    let res = detect.run("bluetoothctl", list("devices"));
    if model.is_fail(res) {
        return res;
    }
    return model.cmd_payload("linux", res, map("devices", parse_bt_devices(string(res.unwrap()["stdout"]))));
}

/// Turn the default BlueZ controller radio on or off; often needs root.
public fn bt_set_power(on: bool) {
    if not detect.binary_exists("bluetoothctl") {
        return model.unsupported("bt_set_power", "Install bluez/bluetoothctl or set SPID3R_CONN_BLUETOOTHCTL.");
    }
    let state = "off";
    if on {
        state = "on";
    }
    let res = detect.run("bluetoothctl", list("power", state));
    return model.cmd_payload("linux", res, map("powered", on));
}

/// CPU identity from lscpu; adds dmidecode when it is already available.
public fn board_info() {
    if not detect.binary_exists("lscpu") {
        return model.unsupported("board_info", "Install util-linux/lscpu or set SPID3R_CONN_LSCPU.");
    }
    let res = detect.run("lscpu", list());
    if model.is_fail(res) {
        return res;
    }
    let text = string(res.unwrap()["stdout"]);
    let out = map(
        "architecture", model.labelled(text, "Architecture"),
        "vendor", model.labelled(text, "Vendor ID"),
        "model", model.labelled(text, "Model name"),
        "cpus", model.labelled(text, "CPU(s)"),
        "hypervisor", model.labelled(text, "Hypervisor vendor"),
        "dmidecode", ""
    );
    if detect.binary_exists("dmidecode") {
        let dmi = detect.run("dmidecode", list("-t", "system", "-t", "baseboard"));
        if not model.is_fail(dmi) {
            out.set("dmidecode", string(dmi.unwrap()["stdout"]));
        }
    }
    return model.cmd_payload("linux", res, out);
}

/// Temperature sensors from lm-sensors (`sensors -u`).
public fn sensors_read() {
    if not detect.binary_exists("sensors") {
        return model.unsupported("sensors_read", "Install lm-sensors or set SPID3R_CONN_SENSORS.");
    }
    let res = detect.run("sensors", list("-u"));
    if model.is_fail(res) {
        return res;
    }
    return model.cmd_payload("linux", res, map("sensors", parse_sensors(string(res.unwrap()["stdout"]))));
}

/// Network devices from NetworkManager.
public fn interfaces() {
    if not detect.binary_exists("nmcli") {
        return model.unsupported("interfaces", "Install NetworkManager/nmcli or set SPID3R_CONN_NMCLI.");
    }
    let res = detect.run("nmcli", list("-t", "-f", "DEVICE,TYPE,STATE,CONNECTION", "device"));
    if model.is_fail(res) {
        return res;
    }
    return model.cmd_payload("linux", res, map("interfaces", parse_interfaces(string(res.unwrap()["stdout"]))));
}
