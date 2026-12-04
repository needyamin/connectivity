// cli.mt — `sconn`, the Connectivity command-line client.

import "lib" as conn;
import "model" as model;

fn print_usage() {
    println("sconn v" + conn.VERSION + " — Cross-platform device connectivity for Spid3r (" + conn.os_name() + ")");
    println("");
    println("USAGE:");
    println("  sconn <command> [args...] [--json]");
    println("");
    println("DISCOVERY:");
    println("  os                              Show host OS and backend");
    println("  caps                            Show capability summary");
    println("  probe                           Show resolved tools and missing tools");
    println("");
    println("NETWORK:");
    println("  interfaces                      List network interfaces");
    println("  wifi status                     Show active Wi-Fi network");
    println("  wifi list                       List nearby Wi-Fi networks");
    println("  wifi connect <ssid> [password]  Connect to a network");
    println("  wifi disconnect <target>        Disconnect/remove a network");
    println("");
    println("BLUETOOTH:");
    println("  bt status                       Show Bluetooth state");
    println("  bt list                         List Bluetooth devices");
    println("  bt power on|off                 Toggle Bluetooth where supported");
    println("");
    println("HARDWARE:");
    println("  board                           Show board/system identity");
    println("  sensors                         Read available temperature sensors");
    println("");
    println("FLAGS:");
    println("  --json                          Machine-readable output");
    println("  -h, --help | -V, --version");
}

fn parse_args(raw: list) -> map {
    let pos = list();
    let as_json = false;
    for a in raw {
        let s = string(a);
        if s == "--json" {
            as_json = true;
        } else {
            pos.push(s);
        }
    }
    return map("pos", pos, "json", as_json);
}

fn pos_or(pos: list, i: int, dflt: string) -> string {
    if len(pos) > i {
        return string(pos[i]);
    }
    return dflt;
}

fn emit_err(as_json: bool, msg: string, code: int) -> int {
    if as_json {
        println(json_write(map("ok", false, "error", msg)));
    } else {
        println("error: " + msg);
    }
    return code;
}

fn emit(as_json: bool, res, label: string) -> int {
    if res.is_err() {
        return emit_err(as_json, string(res.unwrap_err()), 1);
    }
    let m = res.unwrap();
    if as_json {
        m.set("ok", true);
        println(json_write(m));
        return 0;
    }
    println(label);
    for (k, v) in m {
        if k == "stdout" or k == "stderr" or k == "raw" or k == "dmidecode" or k == "sample" {
            continue;
        }
        println("  " + string(k) + ": " + string(v));
    }
    if m.has("stdout") {
        let raw = string(m["stdout"]).trim();
        if len(raw) > 0 {
            println("raw:");
            let rows = model.text_lines(raw);
            let i = 0;
            while i < len(rows) and i < 12 {
                println("  " + string(rows[i]));
                i += 1;
            }
            if len(rows) > 12 {
                println("  ... " + string(len(rows) - 12) + " more lines (use --json for full output)");
            }
        }
    }
    return 0;
}

fn cmd_wifi(as_json: bool, pos: list) -> int {
    if len(pos) < 2 {
        return emit_err(as_json, "usage: sconn wifi status|list|connect|disconnect", 2);
    }
    let sub = string(pos[1]).lower();
    if sub == "status" {
        return emit(as_json, conn.wifi_status(), "Wi-Fi status");
    }
    if sub == "list" {
        return emit(as_json, conn.wifi_list(), "Wi-Fi networks");
    }
    if sub == "connect" {
        if len(pos) < 3 {
            return emit_err(as_json, "usage: sconn wifi connect <ssid> [password]", 2);
        }
        return emit(as_json, conn.wifi_connect(string(pos[2]), pos_or(pos, 3, "")), "Wi-Fi connect");
    }
    if sub == "disconnect" {
        if len(pos) < 3 {
            return emit_err(as_json, "usage: sconn wifi disconnect <target>", 2);
        }
        return emit(as_json, conn.wifi_disconnect(string(pos[2])), "Wi-Fi disconnect");
    }
    return emit_err(as_json, "unknown wifi command: " + sub, 2);
}

fn cmd_bt(as_json: bool, pos: list) -> int {
    if len(pos) < 2 {
        return emit_err(as_json, "usage: sconn bt status|list|power on|off", 2);
    }
    let sub = string(pos[1]).lower();
    if sub == "status" {
        return emit(as_json, conn.bt_status(), "Bluetooth status");
    }
    if sub == "list" {
        return emit(as_json, conn.bt_list(), "Bluetooth devices");
    }
    if sub == "power" {
        let state = pos_or(pos, 2, "").lower();
        if state != "on" and state != "off" {
            return emit_err(as_json, "usage: sconn bt power on|off", 2);
        }
        return emit(as_json, conn.bt_set_power(state == "on"), "Bluetooth power");
    }
    return emit_err(as_json, "unknown bt command: " + sub, 2);
}

fn main() {
    let parsed = parse_args(args());
    let pos = parsed["pos"];
    let as_json = bool(parsed["json"]);
    if len(pos) == 0 {
        print_usage();
        return 0;
    }

    let sub = string(pos[0]).lower();
    if sub == "help" or sub == "-h" or sub == "--help" {
        print_usage();
        return 0;
    }
    if sub == "version" or sub == "-v" or sub == "--version" {
        if as_json {
            println(json_write(map(
                "ok", true,
                "name", "sconn",
                "version", conn.VERSION,
                "os", conn.os_name(),
                "backend", conn.backend_name()
            )));
        } else {
            println("sconn " + conn.VERSION + " (" + conn.os_name() + ", " + conn.backend_name() + ")");
        }
        return 0;
    }
    if sub == "os" {
        if as_json {
            println(json_write(map(
                "ok", true,
                "os", conn.os_name(),
                "backend", conn.backend_name(),
                "windows", conn.is_windows(),
                "linux", conn.is_linux(),
                "macos", conn.is_macos()
            )));
        } else {
            println("os:      " + conn.os_name());
            println("backend: " + conn.backend_name());
            println("windows: " + string(conn.is_windows()));
            println("linux:   " + string(conn.is_linux()));
            println("macos:   " + string(conn.is_macos()));
        }
        return 0;
    }
    if sub == "caps" {
        return emit(as_json, conn.capabilities(), "Capability summary");
    }
    if sub == "probe" {
        return emit(as_json, conn.probe(), "Capability probe");
    }
    if sub == "interfaces" {
        return emit(as_json, conn.interfaces(), "Network interfaces");
    }
    if sub == "wifi" {
        return cmd_wifi(as_json, pos);
    }
    if sub == "bt" {
        return cmd_bt(as_json, pos);
    }
    if sub == "board" {
        return emit(as_json, conn.board_info(), "Board identity");
    }
    if sub == "sensors" {
        return emit(as_json, conn.sensors_read(), "Sensors");
    }
    return emit_err(as_json, "unknown command: " + sub, 2);
}
