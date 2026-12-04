// detect.mt — OS detection, tool discovery and capability probing.
//
// Every backend call goes through run() so command execution and result
// shapes stay consistent. No shell interpreter is ever involved.

/// Detect host OS: "windows", "macos" or "linux".
public fn os_name() -> string {
    let win = env("OS");
    if win.is_some() {
        let w = string(win.unwrap()).lower();
        if w.contains("windows") {
            return "windows";
        }
    }
    let u = exec_capture("uname", list("-s"), null);
    if u.is_ok() {
        let cap = u.unwrap();
        if int(cap["code"]) == 0 {
            let s = string(cap["stdout"]).trim().lower();
            if s.contains("darwin") {
                return "macos";
            }
            if s.contains("linux") {
                return "linux";
            }
        }
    }
    return "linux";
}

public fn is_windows() -> bool {
    return os_name() == "windows";
}

public fn is_macos() -> bool {
    return os_name() == "macos";
}

public fn is_linux() -> bool {
    return os_name() == "linux";
}

fn env_path(name: string) -> string {
    let v = env(name);
    if v.is_some() {
        let p = string(v.unwrap()).trim();
        if len(p) > 0 {
            return p;
        }
    }
    return "";
}

fn which_lookup(bin_name: string) -> string {
    let lookup = "which";
    if is_windows() {
        lookup = "where";
    }
    let res = exec_capture(lookup, list(bin_name), null);
    if res.is_err() {
        return "";
    }
    let cap = res.unwrap();
    if int(cap["code"]) != 0 {
        return "";
    }
    let first = string(cap["stdout"]).trim().split("\n");
    if len(first) == 0 {
        return "";
    }
    let p = string(first[0]).trim();
    if len(p) > 0 {
        return p;
    }
    return "";
}

/// Resolve a tool by logical name. Environment overrides win, then PATH.
public fn resolve_binary(kind: string) -> string {
    let upper = kind.upper();
    let p = env_path("SPID3R_CONN_" + upper);
    if len(p) > 0 {
        return p;
    }
    let generic = upper + "_PATH";
    p = env_path(generic);
    if len(p) > 0 {
        return p;
    }
    return which_lookup(kind);
}

public fn binary_exists(kind: string) -> bool {
    return len(resolve_binary(kind)) > 0;
}

/// Execute a binary directly with an argument list (no shell, no globbing).
public fn run(bin: string, argv: list) {
    let resolved = resolve_binary(bin);
    if len(resolved) == 0 {
        return err("Tool not found on PATH: " + bin + ". Install it or set SPID3R_CONN_" + bin.upper() + ".");
    }
    let r = exec_capture(resolved, argv, null);
    if r.is_err() {
        return err("Failed to execute " + bin + ": " + string(r.unwrap_err()));
    }
    let cap = r.unwrap();
    return ok(map(
        "tool", bin,
        "code", int(cap["code"]),
        "stdout", string(cap["stdout"]),
        "stderr", string(cap["stderr"])
    ));
}

/// True when a result payload reports a zero exit code.
public fn ran_ok(res) -> bool {
    if res.is_err() {
        return false;
    }
    let m = res.unwrap();
    return int(m["code"]) == 0;
}

/// Report which capabilities have a usable tool on this machine.
public fn capabilities() {
    let os = os_name();
    let wifi_tool = "netsh";
    let bt_tool = "powershell";
    let board_tool = "systeminfo";
    let sensor_tool = "powershell";
    if os == "linux" {
        wifi_tool = "nmcli";
        bt_tool = "bluetoothctl";
        board_tool = "lscpu";
        sensor_tool = "sensors";
    } elif os == "macos" {
        wifi_tool = "networksetup";
        bt_tool = "system_profiler";
        board_tool = "system_profiler";
        sensor_tool = "powermetrics";
    }
    return ok(map(
        "os", os,
        "wifi", binary_exists(wifi_tool),
        "bluetooth", binary_exists(bt_tool),
        "board", binary_exists(board_tool),
        "sensors", binary_exists(sensor_tool),
        "interfaces", binary_exists(wifi_tool),
        "wifi_tool", resolve_binary(wifi_tool),
        "bluetooth_tool", resolve_binary(bt_tool),
        "board_tool", resolve_binary(board_tool),
        "sensor_tool", resolve_binary(sensor_tool)
    ));
}

/// Same as capabilities() plus the resolved binary path of every known tool.
public fn probe() {
    let os = os_name();
    let tools = list("netsh", "nmcli", "networksetup", "bluetoothctl", "blueutil",
        "system_profiler", "systeminfo", "lscpu", "dmidecode", "sensors", "powermetrics",
        "powershell", "airport");
    let found = list();
    let missing = list();
    for tool in tools {
        let path = resolve_binary(tool);
        if len(path) > 0 {
            found.push(map("tool", tool, "path", path));
        } else {
            missing.push(tool);
        }
    }
    return ok(map(
        "os", os,
        "found", found,
        "missing", missing,
        "capabilities", capabilities().unwrap()
    ));
}
