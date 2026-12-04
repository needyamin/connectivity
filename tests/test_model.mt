// test_model.mt — hardware-independent checks for shared helpers.
import "src/model" as model;

fn check(cond: bool, msg: string) {
    if not cond {
        throw "FAIL: " + msg;
    }
}

fn main() {
    check(model.field(map(), "missing", "fallback") == "fallback", "field fallback");
    check(model.field(map("a", "hello"), "a", "x") == "hello", "field present");
    check(model.ifield(map("n", "12"), "n", -1) == 12, "ifield numeric string");
    check(model.ifield(map("n", "bad"), "n", 7) == 7, "ifield bad value");

    let lines = model.text_lines("  alpha  \n\n beta \n");
    check(len(lines) == 2, "text_lines drops blanks");
    check(string(lines[0]) == "alpha", "text_lines trims first row");

    let ws = model.words("  a\tb   c ");
    check(len(ws) == 3, "words splits whitespace");
    check(string(ws[2]) == "c", "words trims tokens");

    check(model.kv_value("SSID : Office-5G") == "Office-5G", "kv_value simple");
    check(model.labelled("Name: One\nSSID : Two", "ssid") == "Two", "labelled prefix match");

    let packed = model.payload(
        "windows",
        ok(map("tool", "netsh", "code", 0, "stdout", "raw", "stderr", "")),
        map("ssid", "Office")
    );
    check(packed.is_ok(), "payload wraps success");
    let m = packed.unwrap();
    check(string(m["os"]) == "windows", "payload OS");
    check(string(m["tool"]) == "netsh", "payload tool");
    check(string(m["ssid"]) == "Office", "payload parsed field");

    let failed = err("boom");
    check(model.is_fail(failed), "is_fail detects error");
    check(model.reason(failed) == "boom", "reason returns error text");
    check(model.reason(packed) == "", "reason empty on success");

    let command_ok = ok(map("code", 0, "stdout", "ok", "stderr", ""));
    check(not model.is_fail(model.cmd_payload("linux", command_ok, map())), "cmd_payload success");
    let command_bad = ok(map("code", 1, "stdout", "", "stderr", "denied"));
    let bad = model.cmd_payload("linux", command_bad, map());
    check(model.is_fail(bad), "cmd_payload non-zero code");
    check(model.reason(bad) == "denied", "cmd_payload stderr reason");

    check(model.safe_token("My Network-5"), "safe_token allows normal SSID");
    check(not model.safe_token("net;evil"), "safe_token blocks semicolon");
    check(not model.safe_token("a|b"), "safe_token blocks pipe");
    check(model.safe_secret(""), "safe_secret allows empty");
    check(not model.safe_secret("abcdefghijklmnopqrstuvwxyz0123456789abcdefghijklmnopqrstuvwxyz0123456789abcdefghijklmnopqrstuvwxyz0123456789abcdefghijklmnopqrstuvwxyz0123456789"), "safe_secret length cap");

    println("test_model: ok");
}
