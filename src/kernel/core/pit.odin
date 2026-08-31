package core

// PIT (Intel 8253/8254) programmed for a periodic ~1 kHz IRQ0, giving a 1 ms
// tick. divisor 1193 = 1193182 Hz / 1193 ≈ 1000 Hz. IRQ0 lands on IDT vector 32.

PIT_CHANNEL0 :: u16(0x40)
PIT_COMMAND  :: u16(0x43)
PIT_DIVISOR  :: u16(1193)

tick_ms: u64   // incremented by the IRQ0 handler (see sys.interrupt_handler)

pit_init :: proc "c" () {
    outb(PIT_COMMAND, 0x36)   // channel 0, lo/hi byte, rate generator, binary
    outb(PIT_CHANNEL0, u8(PIT_DIVISOR & 0xFF))
    outb(PIT_CHANNEL0, u8(PIT_DIVISOR >> 8))
}

pit_tick :: proc "c" () {
    tick_ms += 1
}

pit_get_ms :: proc "c" () -> u64 {
    return tick_ms
}

pit_sleep_ms :: proc "c" (ms: u64) {
    target := tick_ms + ms
    for tick_ms < target {
        halt()   // wait for the next interrupt instead of spinning
    }
}
