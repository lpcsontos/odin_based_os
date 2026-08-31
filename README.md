# Odin OS

A small x86_64 hobby operating system written in Odin with a thin assembly boot
path. It boots via GRUB (Multiboot2) into long mode and draws a graphical
desktop on a real linear framebuffer (not legacy `0xB8000` text mode).

Features:

- 1024x768x32 linear framebuffer with a double-buffered software renderer
- A windowing system: draggable windows, minimize/close, a taskbar, desktop icons
- A scrollable text console
- PS/2 keyboard and mouse (i8042 controller initialised, so most laptop
  built-in keyboards work too)
- PIT-driven millisecond timer, PIC-remapped IRQs, a minimal IDT
- ACPI (with QEMU fallback) shutdown button

## Build environment

The build needs Linux tools. On Windows use **WSL2 (Ubuntu)** and run every
command below inside the WSL shell. The Windows project path `D:\...` maps to
`/mnt/d/...` in WSL.

Required tools (Ubuntu package names):

| Tool      | Package(s)                                   | Purpose                          |
|-----------|----------------------------------------------|----------------------------------|
| Odin      | from <https://odin-lang.org/> (in `PATH`)    | compiles the kernel              |
| NASM      | `nasm`                                        | assembles the boot code          |
| ld        | `binutils`                                    | links the kernel                 |
| CMake     | `cmake` (>= 3.20)                             | build orchestration              |
| GRUB      | `grub-pc-bin grub-common xorriso`             | builds the bootable ISO          |
| QEMU      | `qemu-system-x86`                             | runs the OS                      |
| netpbm    | `netpbm` (optional)                           | `screenshot` target              |

## Building and running

```bash
# Configure
cmake -S . -B build

# Build build/os.iso
cmake --build build

# Boot in QEMU
cmake --build build --target run
```

The same targets are available through the generated Makefile inside `build/`:

```bash
cd build
make              # build the ISO
make run          # build, then boot in QEMU (opens a window)
make screenshot   # boot headless and write build/shot.png (needs netpbm)
make usb          # write build/odin-os-usb.img (a hybrid ISO image)
```

## Using it

- Click **Console** to open a text console; type into it, arrow keys scroll.
- Click **SHUTDOWN** in the taskbar to power off (ACPI S5, QEMU port fallback).

## Project structure

```
.
├── src/
│   ├── boot/                  # NASM boot path
│   │   ├── header.asm         # Multiboot2 header + framebuffer request
│   │   ├── main.asm           # 32-bit entry: CPU checks, paging (4 GiB), long mode
│   │   ├── main64.asm         # 64-bit entry: SSE, IDT, calls the Odin kernel
│   │   └── isr.asm            # PIC remap, IDT, interrupt stubs
│   └── kernel/                # Odin kernel
│       ├── kernel.odin            # entry point + main loop
│       ├── desktop.odin           # desktop icons
│       ├── taskbar.odin           # taskbar + shutdown button
│       ├── core/              # package core:    I/O ports, mem ops, bump heap, PIT
│       ├── video/             # package video:   framebuffer, font, console, windowing
│       ├── drivers/           # package drivers: keyboard, mouse, cursor
│       └── sys/               # package sys:     multiboot, IDT dispatch, ACPI
├── targets/
│   ├── linker.ld              # links the kernel at 1 MiB
│   └── grub.cfg               # GRUB menu entry
└── CMakeLists.txt
```

The Odin packages are imported through the `pkg` collection (`pkg:core`,
`pkg:video`, etc.). Odin and assembly files are picked up automatically; add new
assembly files to `ASM_SOURCES` in `CMakeLists.txt`.

## Troubleshooting

- **`odin: command not found`** — ensure Odin is installed and in `PATH`
  (`odin version`).
- **`grub-mkrescue: command not found`** — install the GRUB tools; make sure
  `/usr/lib/grub/i386-pc` exists.
- **Black screen on real hardware** — most laptops are UEFI-only. Install
  `grub-efi-amd64-bin` and rebuild, or enable Legacy/CSM boot in firmware and
  disable Secure Boot. External USB keyboards need a USB stack (not implemented);
  built-in keyboards usually work through the PS/2 (i8042) controller.

## License

In progress.
