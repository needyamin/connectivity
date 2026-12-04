// test_probe.mt — live capability-probe smoke test (no hardware writes).
import "src/lib" as conn;

fn check(cond: bool, msg: string) {
    if not cond {
        throw "FAIL: " + msg;
    }
}

fn main() {
    let os = conn.os_name();
    check(os == "windows" or os == "linux" or os == "macos", "known host OS");

    let backend = conn.backend_name();
    check(backend == "backend_win" or backend == "backend_linux" or backend == "backend_macos", "known backend");

    let caps = conn.capabilities();
    check(caps.is_ok(), "capabilities returns ok");
    let c = caps.unwrap();
    check(c.has("os"), "capabilities has os");
    check(c.has("wifi"), "capabilities has wifi");
    check(c.has("bluetooth"), "capabilities has bluetooth");
    check(c.has("board"), "capabilities has board");
    check(c.has("sensors"), "capabilities has sensors");
    check(c.has("interfaces"), "capabilities has interfaces");

    let probe = conn.probe();
    check(probe.is_ok(), "probe returns ok");
    let p = probe.unwrap();
    check(p.has("found"), "probe has found list");
    check(p.has("missing"), "probe has missing list");
    check(p.has("capabilities"), "probe embeds capabilities");

    println("test_probe: ok (" + os + ", " + backend + ")");
}
