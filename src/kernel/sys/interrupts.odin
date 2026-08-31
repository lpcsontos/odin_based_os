package sys

import "pkg:core"
import "pkg:video"
import "pkg:drivers"

InterruptFrame :: struct {
	r15, r14, r13, r12, r11, r10, r9, r8: u64,
	rbp, rdi, rsi, rdx, rcx, rbx, rax:    u64,
	int_no, err_code:                     u64,
	rip, cs, rflags, rsp, ss:             u64,
}

@export
interrupt_handler :: proc "c" (frame: ^InterruptFrame) {
	switch frame.int_no {
	case 32:
		core.pit_tick()
	case 33:
		drivers.keyboard_interrupt()
	case 44:
		drivers.mouse_interrupt()
	case:
		if frame.int_no < 32 {
			panic_screen(frame)
		}
	}

	if frame.int_no >= 40 && frame.int_no <= 47 {
		core.outb(0xA0, 0x20)
	}
	if frame.int_no >= 32 && frame.int_no <= 47 {
		core.outb(0x20, 0x20)
	}
}

panic_screen :: proc "c" (frame: ^InterruptFrame) {
	video.fill_rect(0, 0, video.fb.width, 20, 0xb00020)
	video.print("CPU EXCEPTION  int=")
	video.print_u32(u32(frame.int_no))
	video.print("  err=")
	video.print_hex(u32(frame.err_code))
	video.print("  rip=")
	video.print_hex(u32(frame.rip))
	video.present()
	for {
		core.halt()
	}
}
