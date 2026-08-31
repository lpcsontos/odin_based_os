package drivers

import "pkg:core"
import "pkg:video"

mouse_x: i32
mouse_y: i32
mouse_left:  bool
mouse_right: bool

mouse_cycle:  u32
mouse_packet: [3]u8

ps2_wait_write :: proc "c" () {
	for _ in 0 ..< 100000 {
		if core.inb(0x64) & 0x02 == 0 {
			return
		}
	}
}

ps2_wait_read :: proc "c" () {
	for _ in 0 ..< 100000 {
		if core.inb(0x64) & 0x01 != 0 {
			return
		}
	}
}

mouse_write :: proc "c" (b: u8) {
	ps2_wait_write(); core.outb(0x64, 0xD4)
	ps2_wait_write(); core.outb(0x60, b)
}

mouse_read :: proc "c" () -> u8 {
	ps2_wait_read()
	return core.inb(0x60)
}

mouse_init :: proc "c" () {
	ps2_wait_write(); core.outb(0x64, 0xA8)

	ps2_wait_write(); core.outb(0x64, 0x20)
	status := mouse_read()
	status |= 0x02
	status &= ~u8(0x20)
	ps2_wait_write(); core.outb(0x64, 0x60)
	ps2_wait_write(); core.outb(0x60, status)

	mouse_write(0xF6); _ = mouse_read()
	mouse_write(0xF4); _ = mouse_read()

	mouse_x = i32(video.fb.width / 2)
	mouse_y = i32(video.fb.height / 2)
	mouse_cycle = 0
}

mouse_interrupt :: proc "c" () {
	b := core.inb(0x60)
	switch mouse_cycle {
	case 0:
		if b & 0x08 == 0 {
			return
		}
		mouse_packet[0] = b
		mouse_cycle = 1
	case 1:
		mouse_packet[1] = b
		mouse_cycle = 2
	case 2:
		mouse_packet[2] = b
		mouse_cycle = 0

		flags := mouse_packet[0]
		if flags & 0xC0 != 0 {
			return
		}

		dx := i32(mouse_packet[1])
		dy := i32(mouse_packet[2])
		if flags & 0x10 != 0 { dx -= 256 }
		if flags & 0x20 != 0 { dy -= 256 }

		mouse_left = (flags & 0x01) != 0
		mouse_right = (flags & 0x02) != 0

		mouse_x += dx
		mouse_y -= dy

		if mouse_x < 0 { mouse_x = 0 }
		if mouse_y < 0 { mouse_y = 0 }
		if mouse_x > i32(video.fb.width - 1) { mouse_x = i32(video.fb.width - 1) }
		if mouse_y > i32(video.fb.height - 1) { mouse_y = i32(video.fb.height - 1) }
	}
}
