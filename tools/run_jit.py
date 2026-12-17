#!/usr/bin/env python3
"""Run a Wolkara External JIT build on a device, servicing the jit26 arena
protocol from this Mac with LLDB instead of a sideloader's JIT enabler.

Text-driven LLDB driver (modeled on tools/probe_device_execution.py, which is
proven on CoreDevice): launch stopped, attach, service the runtime's jit26
requests, then detach before guest entry. See Documents/native-guest.log
in the app container for the subsequent guest startup and exit.

  python3 tools/run_jit.py --device <hw-udid> --bundle com.you.wolkaradiag \
      --app <.app dir> -- --app=wow-forever
"""
import argparse
import json
import os
import re
import selectors
import subprocess
import time
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def launch_arguments(extra):
    # With arguments the launcher no longer uses its ordinary icon-launch
    # default. --app selects a profile, but only a native run starts it.
    if "--app=wow-forever" not in extra:
        return extra
    flags = []
    if not any(arg.startswith("--execution-mode=") for arg in extra):
        flags.append("--execution-mode=external-jit")
    if "--native-startup" not in extra and "--native-initializer" not in extra:
        flags.append("--native-startup")
    return flags + extra


def jit26_stop(stop):
    # serve_one changes the selected thread's PC. Match its guard symbol,
    # or LLDB's current instruction when the build has no debug symbols.
    selected = stop.partition(b"* thread #")[2]
    thread = re.split(rb"\n\s*thread #", selected, maxsplit=1)[0]
    if not re.search(rb"stop reason = (EXC_BREAKPOINT|signal SIGTRAP|breakpoint)\b", thread):
        return False
    return bool(re.search(rb"frame #0:[^\n]*\bjit26_(prepare_region|detach)\b"
                          rb"|->\s+0x[^\n]*\bbrk\s+#0xf00d\b", thread))


class Lldb:
    def __init__(self, log_path, core):
        self.p = subprocess.Popen(["xcrun", "lldb", "--no-lldbinit"],
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=subprocess.STDOUT, bufsize=0)
        self.sel = selectors.DefaultSelector()
        self.sel.register(self.p.stdout, selectors.EVENT_READ)
        self.buf = bytearray()
        self.cursor = 0
        self.log_path = log_path
        self.core = core.encode()

    def save(self):
        # LLDB echoes the device select command.
        self.log_path.write_bytes(self.buf.replace(self.core, b"<device>"))

    def send(self, cmd):
        self.p.stdin.write((cmd + "\n").encode()); self.p.stdin.flush()

    def expect(self, pattern, timeout=40):
        deadline = time.monotonic() + timeout
        # A pipe read can split a line or include the next event.
        while True:
            m = re.search(pattern + rb"|^error: [^\n]*\n", self.buf[self.cursor:], re.M)
            if m:
                self.cursor += m.end()
                self.save()
                if m[0].startswith(b"error:"):
                    raise RuntimeError(m[0].decode(errors="replace").strip())
                return m[0]
            remaining = deadline - time.monotonic()
            if remaining <= 0 or not self.sel.select(timeout=remaining):
                break
            chunk = os.read(self.p.stdout.fileno(), 65536)
            if not chunk:
                raise RuntimeError("LLDB closed its output")
            self.buf.extend(chunk)
        raise TimeoutError("LLDB did not report " + pattern.decode())

    def wait_for_stop(self, pid, timeout):
        # CoreDevice stops asynchronously. Wait through the frame listing
        # before sending another command, including on the initial SIGSTOP.
        event = self.expect(rb"Process %d (?:stopped\b[\s\S]*?Target \d+:[^\n]*stopped\."
                            rb"|exited[^\n]*\n|detached)" % pid, timeout)
        if not event.startswith(b"Process %d stopped" % pid):
            raise RuntimeError(event.decode(errors="replace").strip() + " before jit26 detach")
        return event

    def close(self):
        try:
            self.send("quit")
            self.p.wait(timeout=5)
        except (OSError, subprocess.TimeoutExpired):
            self.p.kill()
            self.p.wait()
        finally:
            self.sel.close()
            self.p.stdin.close()
            self.p.stdout.close()
            self.save()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--device", required=True)
    ap.add_argument("--bundle", required=True)
    ap.add_argument("--app", type=Path, required=True)
    ap.add_argument("--max-stops", type=int, default=32)
    ap.add_argument("--stop-timeout", type=int, default=300)
    ap.add_argument("extra", nargs="*")
    args = ap.parse_args()
    os.environ.setdefault("DEVELOPER_DIR", "/Applications/Xcode.app/Contents/Developer")

    run_id = uuid.uuid4().hex
    out = ROOT / "logs" / ("jit-" + run_id)
    out.mkdir(parents=True, exist_ok=True)
    # Keep the device identifiers from the launch JSON out of the logs.
    launch = subprocess.run(
        ["xcrun", "devicectl", "device", "process", "launch", "--terminate-existing",
         "--start-stopped", "--device", args.device, "--json-output", "-",
         args.bundle] + launch_arguments(args.extra), text=True, capture_output=True, timeout=120)
    if launch.returncode:
        print(launch.stderr.replace(args.device, "<device>")); return 1
    result = json.loads(launch.stdout)["result"]
    pid = result["process"]["processIdentifier"]
    core = result["deviceIdentifier"]
    (out / "launch.log").write_text(launch.stderr.replace(args.device, "<device>").replace(core, "<device>"))
    print("[run_jit] launched %s pid=%d" % (args.bundle, pid))

    main_bin = args.app / args.app.name[:-4]
    sym = main_bin if main_bin.exists() else (args.app / "Host")
    bridge = ROOT / "tools" / "jit26_bridge.py"
    L = Lldb(out / "lldb.log", core)
    detached = False
    prepared = 0
    try:
        L.send("target create " + json.dumps(str(sym)))
        L.send("command script import " + json.dumps(str(bridge)))
        L.send("device select " + core)
        L.send("device process attach --pid " + str(pid))
        L.wait_for_stop(pid, timeout=40)
        deadline = time.monotonic() + args.stop_timeout
        for _ in range(args.max_stops):
            L.send("process continue")
            stop = L.wait_for_stop(pid, deadline - time.monotonic())
            if not jit26_stop(stop):
                continue
            L.send("script jit26_bridge.serve_one(lldb.debugger)")
            line = L.expect(rb"JIT26_RESULT: [^\n]*\n", timeout=30).decode().strip()
            print("[run_jit]", line)
            if line.startswith("JIT26_RESULT: prepared "):
                prepared += 1
            elif line == "JIT26_RESULT: detach":
                L.send("process detach --keep-stopped false")
                L.expect(rb"Process %d detached" % pid, timeout=20)
                detached = True
                break
            elif not line.startswith("JIT26_RESULT: alloc_failed "):
                raise RuntimeError("unexpected jit26 result")
            # A null answer lets DebuggerArena retry and request smaller sizes.
            deadline = time.monotonic() + args.stop_timeout
        else:
            raise RuntimeError("stop limit reached before jit26 detach")
    except (OSError, RuntimeError) as e:
        print("[run_jit]", e)
    finally:
        L.close()
    print("[run_jit] prepared=%d detached=%s evidence=%s" % (prepared, detached, out))
    return 0 if detached and prepared else 1


if __name__ == "__main__":
    raise SystemExit(main())
