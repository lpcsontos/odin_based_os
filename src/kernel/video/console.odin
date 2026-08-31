package video

import "pkg:core"

CON_CW    :: u32(8)
CON_CH    :: u32(16)
CON_WIN_W :: u32(620)
CON_WIN_H :: u32(400)
CON_PAD_X :: u32(8)
CON_PAD_Y :: u32(6)

CON_MAX_COLS :: 76
CON_MAX_ROWS :: 512
MAX_CONSOLES :: 8

KEY_UP    :: u8(0xC8)
KEY_DOWN  :: u8(0xD0)
KEY_LEFT  :: u8(0xCB)
KEY_RIGHT :: u8(0xCD)

ConsoleInstance :: struct {
    win_id:        u32,
    col, row:      u32,
    cols, rows:    u32,
    fg, bg:        u32,
    scroll_offset: u32,
    active:        bool,
    buf:           [CON_MAX_ROWS][CON_MAX_COLS]u8,
    fg_buf:        [CON_MAX_ROWS][CON_MAX_COLS]u32,
    cursor_timer: u32,
    cursor_visible: bool,
}

consoles:     [MAX_CONSOLES]ConsoleInstance
console_count: u32
console_callbacks_set: bool = false
first_console_id: u32 = 0

con_find_by_win_id :: proc "c" (win_id: u32) -> ^ConsoleInstance {
    for i in 0 ..< MAX_CONSOLES {
        if consoles[i].active && consoles[i].win_id == win_id {
            return &consoles[i]
        }
    }
    return nil
}

con_find_free_slot :: proc "c" () -> ^ConsoleInstance {
    for i in 0 ..< MAX_CONSOLES {
        if !consoles[i].active { return &consoles[i] }
    }
    return nil
}

con_clear_buf :: proc "c" (c: ^ConsoleInstance) {
    for r in 0 ..< CON_MAX_ROWS {
        for col in 0 ..< CON_MAX_COLS {
            c.buf[r][col]    = 0
            c.fg_buf[r][col] = COL_TEXT
        }
    }
}

con_text_origin :: proc "c" (win: ^Window, ox, oy: ^u32) {
    ox^ = win.x + BORDER_W + CON_PAD_X
    oy^ = win.y + TITLEBAR_H + CON_PAD_Y
}

console_gc :: proc "c" () {
    for i in 0 ..< MAX_CONSOLES {
        if consoles[i].active {
            if wm_find_by_id(consoles[i].win_id) == nil {
                consoles[i].active = false
                if console_count > 0 { console_count -= 1 }
            }
        }
    }
}

console_spawn :: proc "c" (start_x, start_y: u32) -> u32 {
    slot := con_find_free_slot()
    if slot == nil { return 0 }

    win_id := wm_add_window(Window{
        x        = start_x,
        y        = start_y,
        w        = CON_WIN_W,
        h        = CON_WIN_H,
        title    = "Console",
        bg_color = COL_PANEL,
    })
    if win_id == 0 { return 0 }

    slot.win_id        = win_id
    slot.active        = true
    slot.col           = 0
    slot.row           = 0
    slot.scroll_offset = 0
    slot.fg            = COL_TEXT
    slot.bg            = COL_PANEL

    inner_w := CON_WIN_W - BORDER_W * 2 - CON_PAD_X * 2
    inner_h := CON_WIN_H - TITLEBAR_H - BORDER_W - CON_PAD_Y * 2
    slot.cols = inner_w / CON_CW
    slot.rows = inner_h / CON_CH
    if slot.cols > CON_MAX_COLS { slot.cols = CON_MAX_COLS }

    con_clear_buf(slot)

    // The kernel owns the draw callback (window_draw_cb); we only register the
    // input handler here.
    if !console_callbacks_set {
        window_input_cb       = console_on_input
        console_callbacks_set = true
    }

    con_print(slot, "> ")

    console_count += 1
    return win_id
}

console_init :: proc "c" (hbase: uintptr, hsize: uintptr, mem_total: u64, regions: u32) {
    px := (fb.width  - CON_WIN_W) / 2
    py := (fb.height - CON_WIN_H) / 2

    first_console_id = console_spawn(px, py)   // global: print()/print_hex() use it
    slot := con_find_by_win_id(first_console_id)
    if slot == nil { return }

    con_print(slot, "Odin OS  --  Console\n")
    con_print(slot, "Free RAM: ")
    con_print_u32(slot, u32(mem_total / (1024 * 1024)))
    con_print(slot, " MiB   (")
    con_print_u32(slot, regions)
    con_print(slot, " regions)\n")
    con_print(slot, "Heap: ")
    con_print_u32(slot, u32(uintptr(hsize) / (1024 * 1024)))
    con_print(slot, " MiB @ 0x")
    con_print_hex(slot, u32(hbase))
    con_newline(slot)
}



console_on_draw :: proc "c" (win_id: u32, focused: bool) {
    slot := con_find_by_win_id(win_id)
    if slot == nil { return }

    win := wm_find_by_id(win_id)
    if win == nil { return }

    clip_x := win.x + BORDER_W
    clip_y := win.y + TITLEBAR_H
    clip_w := win.w - BORDER_W * 2
    clip_h := win.h - TITLEBAR_H - BORDER_W

    ox, oy: u32
    con_text_origin(win, &ox, &oy)

    visible_rows := clip_h / CON_CH
    last_row := slot.row
    if last_row >= CON_MAX_ROWS { last_row = CON_MAX_ROWS - 1 }

    start_row := i32(last_row) - i32(visible_rows) + 1 - i32(slot.scroll_offset)
    if start_row < 0 { start_row = 0 }

    for r in 0 ..< visible_rows {
        buf_row := start_row + i32(r)
        if buf_row >= CON_MAX_ROWS { break }

        for c in 0 ..< slot.cols {
            ch := slot.buf[buf_row][c]
            if ch != 0 {
                px := ox + c * CON_CW
                py := oy + r * CON_CH
                if px >= clip_x && px + CON_CW <= clip_x + clip_w &&
                   py >= clip_y && py + CON_CH <= clip_y + clip_h {
                    draw_char16(ch, px, py, slot.fg_buf[buf_row][c])
                }
            }
        }
    }

    if slot.scroll_offset > 0 && focused {
        draw_string("^ scroll", win.x + win.w - 72, win.y + 6, COL_SUBTLE, 1)
    }

    cx := i32(ox) + i32(slot.col) * i32(CON_CW)
    cy := i32(oy) + (i32(slot.row) - start_row) * i32(CON_CH)

    if cy >= i32(oy) && cy < i32(oy) + i32(visible_rows * CON_CH) {
        fill_rect(
            u32(cx),
            u32(cy + i32(CON_CH) - 2),
            CON_CW,
            2,
            COL_TEXT
        )
    }
}


console_on_input :: proc "c" (win_id: u32, ch: u8) {
    slot := con_find_by_win_id(win_id)
    if slot == nil { return }

    switch ch {
    case KEY_UP:
        if slot.scroll_offset + 1 < (CON_MAX_ROWS - slot.rows) {
            slot.scroll_offset += 1
        }
    case KEY_DOWN:
        if slot.scroll_offset > 0 {
            slot.scroll_offset -= 1
        }
    case KEY_LEFT:
        if slot.col > 0 {
            slot.col -= 1
        }

    case KEY_RIGHT:
        if slot.col < slot.cols - 1 {
            slot.col += 1
        }
    case:
        slot.scroll_offset = 0
        con_putchar(slot, ch)
    }
}


con_scroll :: proc "c" (slot: ^ConsoleInstance) {
    for r in 0 ..< CON_MAX_ROWS - 1 {
        for c in 0 ..< slot.cols {
            slot.buf[r][c]    = slot.buf[r + 1][c]
            slot.fg_buf[r][c] = slot.fg_buf[r + 1][c]
        }
    }
    for c in 0 ..< slot.cols {
        slot.buf[CON_MAX_ROWS - 1][c]    = 0
        slot.fg_buf[CON_MAX_ROWS - 1][c] = COL_TEXT
    }
}

con_newline :: proc "c" (slot: ^ConsoleInstance) {
    slot.col = 0
    slot.row += 1
    if slot.row >= CON_MAX_ROWS {
        con_scroll(slot)
        slot.row = CON_MAX_ROWS - 1
    }
    slot.col = 0
    slot.buf[slot.row][0] = '>'
    slot.col = 2
}

con_putchar :: proc "c" (slot: ^ConsoleInstance, c: u8) {
    switch c {
    case '\n': con_newline(slot); return
    case '\r': slot.col = 0; return
    case '\t':
        slot.col = (slot.col + 4) & ~u32(3)
        if slot.col >= slot.cols { con_newline(slot) }
        return
    case '\b':
        if slot.col > 2 {

            slot.col -= 1

            for i := slot.col; i < slot.cols-1; i += 1 {
                slot.buf[slot.row][i]    = slot.buf[slot.row][i+1]
                slot.fg_buf[slot.row][i] = slot.fg_buf[slot.row][i+1]
            }

            slot.buf[slot.row][slot.cols-1]    = 0
            slot.fg_buf[slot.row][slot.cols-1] = slot.fg
        }
        return
    }

    if slot.col < slot.cols-1 {
        for i := slot.cols-1; i > slot.col; i -= 1 {
            slot.buf[slot.row][i]    = slot.buf[slot.row][i-1]
            slot.fg_buf[slot.row][i] = slot.fg_buf[slot.row][i-1]
        }

        slot.buf[slot.row][slot.col]    = c
        slot.fg_buf[slot.row][slot.col] = slot.fg

        slot.col += 1
        return
    }
    slot.col += 1
    if slot.col >= slot.cols { con_newline(slot) }
}


con_print :: proc "c" (slot: ^ConsoleInstance, s: string) {
    for i in 0 ..< len(s) { con_putchar(slot, s[i]) }
}

con_print_u32 :: proc "c" (slot: ^ConsoleInstance, value: u32) {
    if value == 0 { con_putchar(slot, '0'); return }
    buf: [10]u8
    n, count := value, 0
    for n > 0 { buf[count] = u8('0') + u8(n % 10); n /= 10; count += 1 }
    for k := count - 1; k >= 0; k -= 1 { con_putchar(slot, buf[k]) }
}

con_print_hex :: proc "c" (slot: ^ConsoleInstance, value: u32) {
    digits := "0123456789abcdef"
    for i in 0 ..< 8 {
        nib := (value >> (u32(7 - i) * 4)) & 0xF
        con_putchar(slot, digits[int(nib)])
    }
}

print :: proc "c" (s: string) {
    slot := con_find_by_win_id(first_console_id)
    if slot != nil { con_print(slot, s) }
}

print_u32 :: proc "c" (value: u32) {
    slot := con_find_by_win_id(first_console_id)
    if slot != nil { con_print_u32(slot, value) }
}

print_hex :: proc "c" (value: u32) {
    slot := con_find_by_win_id(first_console_id)
    if slot != nil { con_print_hex(slot, value) }
}
