package core

inb :: proc "c" (port: u16) -> u8 {
	return asm(u16) -> u8 {
		"inb %dx, %al", "={al},{dx}",
	}(port)
}

outb :: proc "c" (port: u16, value: u8) {
	asm(u16, u8) {
		"outb %al, %dx", "{dx},{al}",
	}(port, value)
}

outw :: proc "c" (port: u16, value: u16) {
	asm(u16, u16) {
		"outw %ax, %dx", "{dx},{ax}",
	}(port, value)
}

io_wait :: proc "c" () {
	outb(0x80, 0)
}

enable_interrupts :: proc "c" () {
	asm() { "sti", "" }()
}

disable_interrupts :: proc "c" () {
	asm() { "cli", "" }()
}

halt :: proc "c" () {
	asm() { "hlt", "" }()
}
