// model.mt — Shared result helpers, defensive parsers and input validation.

/// Build a consistent error for an unsupported or unavailable operation.
public fn unsupported(feature: string, hint: string) {
    return err("Unsupported on this host: " + feature + ". " + hint);
}

/// Return a string field from a map, or a default when absent/null.
public fn field(m: map, key: string, dflt: string) -> string {
    if m.has(key) and m[key] != null {
        return string(m[key]);
    }
    return dflt;
}

/// Return an int field from a map, or a default when absent or non-numeric.
public fn ifield(m: map, key: string, dflt: int) -> int {
    if not m.has(key) or m[key] == null {
        return dflt;
    }
    try {
        return int(m[key]);
    } catch (_e) {
        return dflt;
    }
}

/// Split captured output into non-empty trimmed lines.
public fn text_lines(text: string) -> list {
    let out = list();
    let raw = string(text).trim().split("\n");
    for line in raw {
        let t = string(line).trim();
        if len(t) > 0 {
            out.push(t);
        }
    }
    return out;
}

/// Split a line on spaces, dropping empty tokens. Useful for fixed-width
/// CLI output from airport, bluetoothctl and netsh.
public fn words(s: string) -> list {
    let parts = string(s).replace("\t", " ").split(" ");
    let out = list();
    for p in parts {
        let t = string(p).trim();
        if len(t) > 0 {
            out.push(t);
        }
    }
    return out;
}

/// Extract the value after the first ":" in a line ("Key : value").
public fn kv_value(line: string) -> string {
    let p = string(line).index_of(":");
    if p < 0 {
        return "";
    }
    return string(line).slice(p + 1).trim();
}

/// Find a labelled field in CLI output. Case-insensitive prefix match.
public fn labelled(text: string, label: string) -> string {
    let want = label.trim().lower();
    let rows = text_lines(text);
    for line in rows {
        let low = string(line).lower();
        if low.starts_with(want) {
            let v = kv_value(line);
            if len(v) > 0 {
                return v;
            }
        }
    }
    return "";
}

/// Collect lines that begin with a given prefix, returning the trimmed tail.
public fn collect_prefix(text: string, prefix: string, limit: int) -> list {
    let out = list();
    let want = prefix.trim().lower();
    let rows = text_lines(text);
    for line in rows {
        let low = string(line).lower();
        if low.starts_with(want) {
            out.push(string(line).slice(len(prefix)).trim());
            if len(out) >= limit {
                return out;
            }
        }
    }
    return out;
}

/// Validate a network name / profile token. Blocks shell metacharacters.
public fn safe_token(s: string) -> bool {
    let t = string(s).trim();
    if len(t) < 1 or len(t) > 64 {
        return false;
    }
    for ch in t.split("") {
        if ch == ";" or ch == "|" or ch == "&" or ch == "$" or ch == "`" or
           ch == "\"" or ch == "'" or ch == "\\" or ch == "\n" or ch == "\r" {
            return false;
        }
    }
    return true;
}

/// Validate an optional password. Empty means "use stored profile".
public fn safe_secret(s: string) -> bool {
    let t = string(s);
    if len(t) > 128 {
        return false;
    }
    if len(t) == 0 {
        return true;
    }
    return safe_token(t);
}

/// Wrap a raw command result into a uniform payload map.
public fn payload(os: string, res, parsed: map) {
    let raw = res.unwrap();
    let out = map(
        "os", os,
        "tool", field(raw, "tool", ""),
        "code", ifield(raw, "code", -1),
        "stdout", field(raw, "stdout", ""),
        "stderr", field(raw, "stderr", "")
    );
    for (k, v) in parsed {
        out[k] = v;
    }
    return ok(out);
}

/// True when a Result contains an error string instead of a payload.
public fn is_fail(res) -> bool {
    return res.is_err();
}

/// Error text from a failed Result, or "" for a successful Result.
public fn reason(res) -> string {
    if res.is_err() {
        return string(res.unwrap_err());
    }
    return "";
}

/// Wrap a command Result but turn a non-zero exit code into a readable error.
/// Backends that treat stderr as data can call payload() directly instead.
public fn cmd_payload(os: string, res, parsed: map) {
    if res.is_err() {
        return res;
    }
    let raw = res.unwrap();
    let code = ifield(raw, "code", -1);
    if code != 0 {
        let stderr = field(raw, "stderr", "").trim();
        if len(stderr) > 0 {
            return err(stderr);
        }
        let stdout = field(raw, "stdout", "").trim();
        if len(stdout) > 0 {
            return err(stdout);
        }
        return err("Command exited with code " + string(code) + ".");
    }
    return payload(os, res, parsed);
}

/// Quote a value for use inside a PowerShell -Command string.
public fn ps_quote(s: string) -> string {
    return "'" + string(s).replace("'", "''") + "'";
}
