"""LLDB-side servicer for Wolkara's External JIT (jit26) brk protocol.

runtime/DebuggerArena.c asks an attached debugger for an executable region by
executing `brk #0xf00d` with a selector in x16:
  x16 == 1  prepare: allocate `length` (x1) executable bytes, return the address
            in x0 (x0 on entry is NULL: the debugger picks the address), then let
            the guard `ret`.
  x16 == 0  detach:  the debugger must let go of the process.

This mirrors what StikDebug/StikJIT do: it allocates the region through
debugserver (SBProcess.AllocateMemory with execute permission), which a
development-signed (get-task-allow) process on iOS 26/27 is allowed to run.

Driven from tools/run_jit.py; not imported by the app or the test suite.
"""
import lldb

BRK_SELECTOR_PREPARE = 1
BRK_SELECTOR_DETACH = 0
# `naked` guard is `mov x16,#n ; brk #0xf00d ; ret` — step past the 4-byte brk.
BRK_WIDTH = 4


def _reg(frame, name):
    return frame.FindRegister(name).GetValueAsUnsigned()


def _set_reg(frame, name, value):
    return frame.registers  # touch to ensure liveness
    # (register writes go through SBValue below)


def serve_one(debugger):
    """Service exactly one jit26 brk stop. Called from the text driver only
    after it has seen the process stop. Prints a RESULT line the driver parses."""
    process = debugger.GetSelectedTarget().GetProcess()
    # Use the same thread whose stop the driver matched. Another thread
    # reporting an exception need not be in a jit26 guard.
    frame = process.GetSelectedThread().GetFrameAtIndex(0)
    pc = frame.GetPC()
    # A failed register read must not look like a detach request (zero).
    selector = frame.FindRegister("x16").GetValueAsUnsigned(lldb.LLDB_INVALID_ADDRESS)
    if pc == lldb.LLDB_INVALID_ADDRESS or selector not in (BRK_SELECTOR_PREPARE, BRK_SELECTOR_DETACH):
        print("JIT26_RESULT: invalid guard registers")
        return
    if selector == BRK_SELECTOR_DETACH:
        if frame.SetPC(pc + BRK_WIDTH):
            print("JIT26_RESULT: detach")
        else:
            print("JIT26_RESULT: cannot advance detach PC")
        return
    length = frame.FindRegister("x1").GetValueAsUnsigned()
    if not length:
        print("JIT26_RESULT: invalid arena length")
        return
    err = lldb.SBError()
    perms = (lldb.ePermissionsReadable | lldb.ePermissionsWritable |
             lldb.ePermissionsExecutable)
    addr = process.AllocateMemory(length, perms, err)
    if err.Fail() or addr in (0, -1, lldb.LLDB_INVALID_ADDRESS):
        addr = 0
    if not frame.FindRegister("x0").SetValueFromCString(hex(addr)) or not frame.SetPC(pc + BRK_WIDTH):
        print("JIT26_RESULT: cannot set prepare result or PC")
    elif addr:
        print("JIT26_RESULT: prepared len=%d addr=0x%x" % (length, addr))
    else:
        print("JIT26_RESULT: alloc_failed len=%d err=%s" % (length, err.GetCString()))


def _exception_thread(process):
    """The thread stopped on an exception (our brk), or None."""
    for i in range(process.GetNumThreads()):
        t = process.GetThreadAtIndex(i)
        if t.GetStopReason() == lldb.eStopReasonException:
            return t
    return None


def serve(udid, pid, arena_timeout=90):
    """Attach to pid on udid, service jit26 brks until the guest asks us to
    detach, then let it run on its own."""
    import time
    dbg = lldb.SBDebugger.Create()
    dbg.SetAsync(False)  # Continue() blocks until the next stop
    ci = dbg.GetCommandInterpreter()
    out = lldb.SBCommandReturnObject()
    ci.HandleCommand("device select " + udid, out)
    ci.HandleCommand("device process attach --pid " + str(pid), out)
    target = dbg.GetSelectedTarget()
    process = target.GetProcess()
    if not process or not process.IsValid():
        print("[jit26] attach failed:", out.GetError() or out.GetOutput())
        return False

    served = 0
    deadline = time.monotonic() + arena_timeout
    steps = 0
    while time.monotonic() < deadline and steps < 10000:
        steps += 1
        state = process.GetState()
        if state == lldb.eStateExited:
            print("[jit26] process exited before detach, code", process.GetExitStatus())
            return False
        if state != lldb.eStateStopped:
            process.Continue()
            continue

        thread = _exception_thread(process)
        if thread is None:
            # Initial SIGSTOP at launch, or any non-exception stop: resume.
            process.Continue()
            continue

        frame = thread.GetFrameAtIndex(0)
        pc = frame.GetPC()
        if pc == lldb.LLDB_INVALID_ADDRESS:
            process.Continue()
            continue
        selector = _reg(frame, "x16")

        if selector == BRK_SELECTOR_PREPARE:
            length = _reg(frame, "x1")
            err = lldb.SBError()
            perms = (lldb.ePermissionsReadable | lldb.ePermissionsWritable |
                     lldb.ePermissionsExecutable)
            addr = process.AllocateMemory(length, perms, err)
            if err.Fail() or not addr:
                print("[jit26] AllocateMemory(%d) failed: %s" % (length, err.GetCString()))
                addr = 0  # guest reports "no region" rather than hanging
            frame.FindRegister("x0").SetValueFromCString(hex(addr))
            frame.SetPC(pc + BRK_WIDTH)
            served += 1
            print("[jit26] prepared %d bytes at 0x%x (request #%d)" % (length, addr, served))
            process.Continue()
        elif selector == BRK_SELECTOR_DETACH:
            frame.SetPC(pc + BRK_WIDTH)
            print("[jit26] guest asked debugger to detach after %d region(s)" % served)
            process.Detach()
            print("[jit26] detached cleanly; guest owns %d executable region(s)" % served)
            return served > 0
        else:
            print("[jit26] unexpected exception x16=%d at 0x%x; stepping past" % (selector, pc))
            frame.SetPC(pc + BRK_WIDTH)
            process.Continue()

    print("[jit26] timed out after %d region(s); detaching" % served)
    process.Detach()
    return False
