# BloodRV

**Boot RISC-V Linux on an x86-64 host, one interpreted instruction at a time.** BloodRV models a single RV64 core, 512 MiB of RAM, Sv39 address translation, supervisor traps, timers and a serial console. Blood executes the guest instruction stream. A small C adapter connects the serial device to your terminal.

[Boot walkthrough](ARCHITECTURE.md) · [Decoder](execute.blood) · [Page walker and CPU](main.blood) · [Tests](cpu_tests.blood)

```text
Welcome to Alpine Linux 3.23.8 (riscv64)
root@bloodrv:~# uname -m
riscv64
root@bloodrv:~# fastfetch --logo none --pipe true --structure OS:Kernel:Memory
OS: Alpine Linux v3.23 riscv64
Kernel: Linux 6.18.71-0-lts
Memory: 32.93 MiB / 483.38 MiB (7%)
```

## Boot Alpine

Run these commands from the directory containing `board.dts`. The tested host used x86-64 Linux, [Blood 0.0.27](https://github.com/anomalyco/blood/releases/tag/v0.0.27), Clang 16+, GNU Make 4.3+, Bash, coreutils, curl, GNU tar, gzip, GNU cpio, findutils, sed and the device tree compiler (`dtc`). Python 3 runs the console test. Allow 512 MiB plus host overhead.

```sh
blood --version
dtc --version
make -s run
```

The [download script](fetch.sh) fetches three Alpine artifacts over HTTPS and checks their SHA-256 digests. The [image builder](pack.sh) assembles the RAM filesystem and device trees. Cached files allow offline boots. You can run the interpreter without KVM, QEMU or root privileges.

The machine starts in supervisor mode at the Linux entry point. BloodRV answers the firmware calls Linux needs through the Supervisor Binary Interface (SBI). It skips the machine-mode firmware boot stage.

## At the prompt

Use `fastfetch` to see the guest summary, `cat /proc/cpuinfo` to inspect the CPU and `dmesg` to review kernel messages. The [root profile](profile) defines `ll`, `la` and color-aware `ls`. Use **exit** to power down or **Ctrl+]** to leave immediately. The shell starts at 80 columns by 24 rows. Adjust it with `stty rows 40 cols 120` if needed.

## Trace the first page fault

```sh
RV_TRACE=1 make -s run 2>rv-trace.log
head -n 5 rv-trace.log
```

Exit the guest before reading the log. On the tested kernel, the first trap has cause `0xc`. The supervisor has just enabled virtual memory. The old instruction address faults and the trap vector takes execution to a high virtual address. [Follow the page walk](ARCHITECTURE.md#3-watch-linux-turn-on-paging) to see why the kernel keeps booting.

## Tests and diagnostics

| Command | What to look for |
| --- | --- |
| `make test` | Seven CPU tests, Blood checks and lint, and C diagnostics. No image download required. |
| `make verify` | A real guest boot over a pseudo-terminal, prompt and history checks, fastfetch, poweroff and terminal restoration. See `build/console.log`. |
| `RV_VERBOSE=1 make -s run` | Kernel boot messages, including the transition from early SBI output to ttyS0. |
| `make -B image` | Recheck the cached inputs and rebuild the guest. |

If a download fails, check that the pinned version in `fetch.sh` is still on the mirror. Keep each filename and digest together when updating. If a forced stop leaves the terminal in raw mode, type `stty sane` and press Ctrl+J. A message about the kernel exceeding Blood's test cache limit means the tests will run again.

## Scope

This is an experimental interpreter for one board and a trusted guest. It implements the RV64 integer, multiply/divide, atomic, compressed and floating-point operations needed for this boot. It has no ISA conformance certification. Floating-point arithmetic uses host operations and omits sticky exception flags and some rounding behavior. CSR checks, reserved instruction handling, UART and interrupt arbitration are partial.

The clock advances with interpreter steps and can jump to the next timer on WFI. It is not cycle-accurate. One busy host core is normal. The guest has a transient RAM filesystem, no NIC, no persistent disk and no graphical display. The shell runs as guest root. Avoid running untrusted images or treating the emulator as a security boundary.
