"""Check Linux boot and interact with the real guest through a pseudo-terminal."""
import os
import pty
import select
import subprocess
import termios
import time
from pathlib import Path


def verify():
    master, slave = pty.openpty()
    before = termios.tcgetattr(slave)
    start = time.monotonic()
    log = bytearray()

    offset = 0

    def expect(token):
        nonlocal offset
        while token not in log[offset:]:
            if time.monotonic() - start > 120:
                raise TimeoutError(f"Waiting for {token!r}")
            if select.select([master], [], [], 0.1)[0]:
                log.extend(os.read(master, 8192))
            elif guest.poll() is not None:
                raise RuntimeError(f"Premature guest exit before {token!r}")

        offset = log.index(token, offset) + len(token)

    try:
        with subprocess.Popen(["./build/bloodrv"], stdin=slave, stdout=slave) as guest:
            try:
                home = b"root@bloodrv:~# "
                expect(home)
                boot_time = time.monotonic() - start
                if b"Welcome to Alpine Linux" not in log:
                    raise RuntimeError("Missing Alpine greeting")
                if "RV_VERBOSE" not in os.environ and "RV_TRACE" not in os.environ:
                    if b"[    0." in log or b"Memory: " in log:
                        raise RuntimeError("Unexpected boot output")
                else:
                    if b"Machine model: BloodRV" not in log:
                        raise RuntimeError("Missing verbose boot messages")

                def command(line, result, prompt=home):
                    os.write(master, line + b"\r")
                    expect(result)
                    expect(prompt)

                command(b"uname -m", b"\nriscv64\r")
                command(b"cd /tmp", b"\r\n", b"root@bloodrv:/tmp# ")
                command(b"pwd", b"\n/tmp\r", b"root@bloodrv:/tmp# ")
                command(b"cd", b"\r\n")
                command(b"echo history-check", b"\nhistory-check\r")
                command(b"\x1b[A", b"\nhistory-check\r")
                command(b"echo editX\x7f", b"\nedit\r")
                command(b"fastfetch --version", b"fastfetch 2.56.0")
                command(b"fastfetch --logo none --pipe true --structure OS:Kernel:Memory", b"Memory: ")
                if b"OS: Alpine Linux v3.23 riscv64" not in log or b"Kernel: Linux" not in log:
                    raise RuntimeError("Incomplete fastfetch output")
                os.write(master, b"exit\r")
                expect(b"reboot: Power down")
                if guest.wait(timeout=5) or termios.tcgetattr(slave) != before:
                    raise RuntimeError("Bad exit status or terminal state")
                if b"Illegal instruction" in log or b"Kernel panic" in log:
                    raise RuntimeError("CPU fault or panic")
                print(f"Alpine shell ready in {boot_time:.2f}s. Fastfetch, UART and poweroff passed.")
            finally:
                if guest.poll() is None:
                    guest.kill()
    finally:
        Path("build/verbose.log" if "RV_VERBOSE" in os.environ else "build/console.log").write_bytes(log)
        os.close(slave)
        os.close(master)


if __name__ == "__main__":
    verify()
