# BloodRV • From the first instruction to a shell

[Back to the project](README.md) · [CPU loop](main.blood) · [Board definition](board.dts)

The CPU fetches a guest instruction, translates its address if paging is active, then executes it or raises a trap. Linux eventually uses that same loop to run every instruction of the command you type. Follow the transition with `RV_TRACE=1 make -s run`. The trace goes to stderr, so you can redirect it to a file while leaving the serial console interactive.

## 1. Put bytes in physical memory

[fetch.sh](fetch.sh) pins the minirootfs, linux-lts and fastfetch packages from Alpine 3.23. It extracts the uncompressed RISC-V Linux Image. [pack.sh](pack.sh) adds fastfetch and [/init](init) to the minirootfs, packs a newc archive and substitutes its exact end address into [board.dts](board.dts). Only the fastfetch executable is copied from its package, so apk has no install record for it.

| Guest physical address | What lives there |
| --- | --- |
| 0x0c000000 | Platform interrupt controller, one supervisor context |
| 0x10000000 | Serial port, interrupt source 10 |
| 0x80000000 | Beginning of 512 MiB of little-endian RAM |
| 0x80200000 | First instruction of the Linux Image |
| 0x88000000 | Flattened device tree |
| 0x90000000 | Initramfs |
| 0xa0000000 | First byte beyond RAM |

The entry point in [main.blood](main.blood) sets a0 to hart ID zero and a1 to the device tree address. It starts directly in supervisor mode with paging disabled. Blood handles the necessary Supervisor Binary Interface (SBI) calls itself, including the timer, early console and shutdown. This bypasses the machine-mode firmware stage. There is no OpenSBI binary in the boot path.

## 2. Execute one instruction

`step` checks interrupts, then fetches the first 16 bits at the program counter. If the low two bits are 11, it fetches another halfword. This matters when an instruction crosses a page boundary. An inaccessible second page must fault at its own address while the saved program counter still identifies the start of the instruction.

For a short instruction, [compressed.blood](compressed.blood) expands the encoding and keeps the next PC at PC + 2. Both lengths feed the same decoder in [execute.blood](execute.blood). The decoder reads registers, calculates a result and commits it only when the instruction succeeds. Integer register x0 always reads zero. Arithmetic wraps to the guest register width. The W operations sign-extend a 32-bit result to 64 bits.

An example from [the tests](cpu_tests.blood) starts with 0x4505, a compressed load of 1 into a0. The next 32-bit instruction, 0xffe50513, adds −2 to a0. After six bytes the result is 0xffffffffffffffff. The same loop executes the kernel and every guest process.

## 3. Watch Linux turn on paging

The first trap observed with RV_TRACE was:

```text
pc=ffffffff80001048 epc=0000000080201048 cause=000000000000000c val=0000000080201048
```

Cause 12 is an instruction page fault. Linux has installed an early mapping and pointed its trap vector at the corresponding virtual address. Fetching at the old address traps, and the next step continues at the high address. This is an expected transition during this kernel's startup.

`translate` splits a canonical Sv39 virtual address into three 9-bit indices and a 12-bit page offset. It walks the page tables rooted at satp, checks permissions and superpage alignment, and marks accessed and dirty bits. The translation cache distinguishes fetches, reads, writes, privilege and the SUM/MXR permission flags. Changes to satp and SFENCE.VMA flush the cache.

## 4. Cross into userspace

Linux unpacks the archive and launches /init as PID 1. A user ECALL enters Linux through the supervisor trap vector. A supervisor ECALL invokes the interpreter's SBI handler. SRET restores the saved privilege and PC. The two paths allow an ordinary Alpine process to use Linux system calls without any host syscall translation.

Fastfetch exposed a useful regression. The shell booted successfully while fastfetch died on floating-point sign injection. [float.blood](float.blood) now handles that instruction and the moves, arithmetic and conversions exercised by the guest. Tests include the exact 0x22f78553 and 0xf2000453 instructions from the failures.

## 5. Type a character

The host adapter polls stdin. A received byte sets the UART data-ready bit. When enabled, interrupt source 10 is presented to the supervisor through the emulated PLIC. Linux claims it, reads the character and completes the interrupt. The shell echoes through the UART transmit register. [console.py](console.py) tests both directions over a real pseudo-terminal.

## 6. Read the trace

| Field | How to interpret it |
| --- | --- |
| `n` | Interpreter steps so far. A step may deliver an interrupt. |
| `pc` | Address where execution continues after the step. |
| `epc` | Supervisor exception PC saved at the last trap. |
| `cause` | Trap reason. A set top bit marks an interrupt. |
| `val` | Additional trap information, such as a faulting address. |

A periodic sample can still contain the previous trap's CSR values. Use the current PC and saved exception PC together. If output stops during the handoff from SBI to ttyS0, check `console=ttyS0,115200` in the board description, the interrupt source, and the UART register model before changing the decoder.
