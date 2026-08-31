package drivers

import "pkg:core"

KEY_BUF_SIZE :: 256
key_buf:  [KEY_BUF_SIZE]u8
key_head: u32
key_tail: u32

shift_down: bool
caps_lock:  bool

KEY_UP    :: u8(0xC8)
KEY_DOWN  :: u8(0xD0)
KEY_LEFT  :: u8(0xCB)
KEY_RIGHT :: u8(0xCD)

scancode_ascii := [128]u8{
    0x02 = '1', 0x03 = '2', 0x04 = '3', 0x05 = '4', 0x06 = '5',
    0x07 = '6', 0x08 = '7', 0x09 = '8', 0x0A = '9', 0x0B = '0',
    0x0C = '-', 0x0D = '=', 0x0E = '\b', 0x0F = '\t',
    0x10 = 'q', 0x11 = 'w', 0x12 = 'e', 0x13 = 'r', 0x14 = 't',
    0x15 = 'y', 0x16 = 'u', 0x17 = 'i', 0x18 = 'o', 0x19 = 'p',
    0x1A = '[', 0x1B = ']', 0x1C = '\n',
    0x1E = 'a', 0x1F = 's', 0x20 = 'd', 0x21 = 'f', 0x22 = 'g',
    0x23 = 'h', 0x24 = 'j', 0x25 = 'k', 0x26 = 'l', 0x27 = ';',
    0x28 = '\'', 0x29 = '`', 0x2B = '\\',
    0x2C = 'z', 0x2D = 'x', 0x2E = 'c', 0x2F = 'v', 0x30 = 'b',
    0x31 = 'n', 0x32 = 'm', 0x33 = ',', 0x34 = '.', 0x35 = '/',
    0x39 = ' ',
}

scancode_ascii_shift := [128]u8{
    0x02 = '!', 0x03 = '@', 0x04 = '#', 0x05 = '$', 0x06 = '%',
    0x07 = '^', 0x08 = '&', 0x09 = '*', 0x0A = '(', 0x0B = ')',
    0x0C = '_', 0x0D = '+', 0x0E = '\b', 0x0F = '\t',
    0x10 = 'Q', 0x11 = 'W', 0x12 = 'E', 0x13 = 'R', 0x14 = 'T',
    0x15 = 'Y', 0x16 = 'U', 0x17 = 'I', 0x18 = 'O', 0x19 = 'P',
    0x1A = '{', 0x1B = '}', 0x1C = '\n',
    0x1E = 'A', 0x1F = 'S', 0x20 = 'D', 0x21 = 'F', 0x22 = 'G',
    0x23 = 'H', 0x24 = 'J', 0x25 = 'K', 0x26 = 'L', 0x27 = ':',
    0x28 = '"', 0x29 = '~', 0x2B = '|',
    0x2C = 'Z', 0x2D = 'X', 0x2E = 'C', 0x2F = 'V', 0x30 = 'B',
    0x31 = 'N', 0x32 = 'M', 0x33 = '<', 0x34 = '>', 0x35 = '?',
    0x39 = ' ',
}

keyboard_init :: proc "c" () {
    for core.inb(0x64) & 0x01 != 0 {
        _ = core.inb(0x60)
    }
    ps2_wait_write(); core.outb(0x64, 0xAE)
    ps2_wait_write(); core.outb(0x64, 0x20)
    ps2_wait_read()
    cfg := core.inb(0x60)
    cfg |= 0x01
    cfg |= 0x40
    cfg &= ~u8(0x10)
    ps2_wait_write(); core.outb(0x64, 0x60)
    ps2_wait_write(); core.outb(0x60, cfg)
    ps2_wait_write(); core.outb(0x60, 0xF4)
    ps2_wait_read(); _ = core.inb(0x60)
}

key_enqueue :: proc "c" (ch: u8) {
    next := (key_head + 1) % KEY_BUF_SIZE
    if next != key_tail {
        key_buf[key_head] = ch
        key_head = next
    }
}

keyboard_interrupt :: proc "c" () {
    sc := core.inb(0x60)

    switch sc {
    case 0x2A, 0x36:
        shift_down = true
        return
    case 0xAA, 0xB6:
        shift_down = false
        return
    case 0x3A:
        caps_lock = !caps_lock
        return
    case 0x48:
        key_enqueue(KEY_UP)
        return
    case 0x50:
        key_enqueue(KEY_DOWN)
        return
    case 0x4B:
        key_enqueue(KEY_LEFT)
        return
    case 0x4D:
        key_enqueue(KEY_RIGHT)
        return
    }

    if sc & 0x80 != 0 { return }

    ch: u8
    if shift_down {
        ch = scancode_ascii_shift[sc]
    } else {
        ch = scancode_ascii[sc]
    }
    if ch == 0 { return }

    if caps_lock {
        if ch >= 'a' && ch <= 'z'      { ch -= 32 }
        else if ch >= 'A' && ch <= 'Z' { ch += 32 }
    }

    key_enqueue(ch)
}

key_poll :: proc "c" () -> u8 {
    if key_tail == key_head { return 0 }
    ch := key_buf[key_tail]
    key_tail = (key_tail + 1) % KEY_BUF_SIZE
    return ch
}
