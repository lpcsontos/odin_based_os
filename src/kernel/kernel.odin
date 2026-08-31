package kernel

import "base:runtime"
import "pkg:core"
import "pkg:video"
import "pkg:drivers"
import "pkg:sys"

@export
kernel_odin :: proc "c" (multiboot_info: u32) {
    context = runtime.default_context()

    if !sys.parse_multiboot(multiboot_info) { return }

    sys.parse_memory_map(multiboot_info)

    hbase, hsize := sys.pick_heap_region(0x1000000)
    if hsize == 0 { return }

    core.heap_init(hbase, hsize)
    context.allocator      = core.heap_allocator()
    context.temp_allocator = core.heap_allocator()

    size := int(video.fb.pitch) * int(video.fb.height)
    bb   := core.heap_alloc(size, 64)
    if bb != nil {
        video.backbuffer    = uintptr(bb)
        video.render_target = video.backbuffer
        core.memset32(cast(rawptr)bb, 0, u32(size / 4))
    }

    video.clear(video.COL_BG)

    video.window_draw_cb = video.console_on_draw   // per-window content draw

    desktop_add_icon(32, 80, "Console", .Terminal, open_console_icon)

    video.console_init(hbase, hsize, sys.mem_total_usable, sys.mem_region_count)

    drivers.keyboard_init()
    drivers.mouse_init()
    core.pit_init()
    core.enable_interrupts()

    demo_loop()
}

open_console_icon :: proc "c" () {
    video.console_spawn(0, 0)
}

demo_loop :: proc "c" () {
    prev_mouse_left := false
    last_draw: u64 = 0

    // The PIT wakes us ~1000x/s; poll input every wake but only redraw at ~60fps
    // so we don't burn the CPU repainting the whole framebuffer 1000 times/s.
    FRAME_MS :: u64(16)

    for {
        mx       := drivers.mouse_x
        my       := drivers.mouse_y
        cur_left := drivers.mouse_left

        just_pressed := cur_left && !prev_mouse_left

        if just_pressed {
            if taskbar_shutdown_hit(mx, my) {
                shutdown()
            }

            restore_id := taskbar_minbtn_hit(mx, my)
            if restore_id != 0 {
                video.wm_restore(restore_id)
            }

            desktop_icon_click(mx, my)
            video.wm_mouse_down(u32(mx), u32(my))
        }

        if !cur_left && prev_mouse_left {
            video.wm_mouse_up()
        }

        video.wm_mouse_move(u32(mx), u32(my))

        ch := drivers.key_poll()
        for ch != 0 {
            video.wm_dispatch_key(ch)
            ch = drivers.key_poll()
        }

        prev_mouse_left = cur_left

        now := core.pit_get_ms()
        if now - last_draw >= FRAME_MS {
            last_draw = now

            video.clear(video.COL_BG)
            draw_desktop_icons()
            draw_taskbar()
            video.wm_draw()

            col := u32(video.COL_ACCENT)
            if cur_left { col = 0xe63946 }
            drivers.cursor_show(mx, my, col)

            video.console_gc()
            video.present()
        }

        core.halt()
    }
}
