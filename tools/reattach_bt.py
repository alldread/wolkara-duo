#!/usr/bin/env python3
"""Re-attach LLDB to a live (hung) guest process and dump all thread
backtraces, to find where WoW's first initializer is stuck.

  python3 tools/reattach_bt.py --device <hw-udid> --app <.app> --pid <pid>
"""
import argparse, json, os, re, selectors, subprocess, time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class Lldb:
    def __init__(self, core):
        self.p = subprocess.Popen(["xcrun", "lldb", "--no-lldbinit"],
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=subprocess.STDOUT, bufsize=0)
        self.sel = selectors.DefaultSelector()
        self.sel.register(self.p.stdout, selectors.EVENT_READ)
        self.buf = bytearray()
        self.cursor = 0
        self.core = core.encode()

    def send(self, cmd):
        self.p.stdin.write((cmd + "\n").encode()); self.p.stdin.flush()

    def expect(self, pattern, timeout=60):
        deadline = time.monotonic() + timeout
        while True:
            m = re.search(pattern + rb"|^error: [^\n]*\n", self.buf[self.cursor:], re.M)
            if m:
                self.cursor += m.end()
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

    def close(self):
        try:
            self.send("quit"); self.p.wait(timeout=5)
        except (OSError, subprocess.TimeoutExpired):
            self.p.kill(); self.p.wait()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--device", required=True)
    ap.add_argument("--app", type=Path, required=True)
    ap.add_argument("--pid", type=int, required=True)
    args = ap.parse_args()
    os.environ.setdefault("DEVELOPER_DIR", "/Applications/Xcode.app/Contents/Developer")

    info = subprocess.run(["xcrun", "devicectl", "device", "info", "details",
                           "--device", args.device, "--json-output", "-"],
                          text=True, capture_output=True, timeout=60)
    core = json.loads(info.stdout)["result"]["identifier"]

    main_bin = args.app / args.app.name[:-4]
    sym = main_bin if main_bin.exists() else (args.app / "Host")
    L = Lldb(core)
    try:
        L.send("target create " + json.dumps(str(sym)))
        L.send("device select " + core)
        L.send("device process attach --pid " + str(args.pid))
        L.expect(rb"Process %d (?:stopped|exited)" % args.pid, timeout=60)
        # Let the async stop settle.
        L.send("script import time; time.sleep(1)")
        L.send("thread list")
        L.send("bt all")
        L.send("script print('REATTACH_MARK_DONE')")
        L.expect(rb"REATTACH_MARK_DONE", timeout=60)
        # detach, leave the process running
        L.send("process detach")
        time.sleep(1)
    finally:
        out = (L.buf.replace(core.encode(), b"<device>")).decode(errors="replace")
        print(out)
        L.close()


if __name__ == "__main__":
    raise SystemExit(main())
