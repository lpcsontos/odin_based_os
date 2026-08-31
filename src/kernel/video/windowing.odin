package video

TITLEBAR_H  :: u32(24)
CLOSE_BTN_W :: u32(16)
CLOSE_BTN_H :: u32(16)
MIN_BTN_W   :: u32(16)
MIN_BTN_H   :: u32(16)
BORDER_W    :: u32(1)
MAX_WINDOWS :: 16
TASKBAR_H   :: u32(40)

Window_Draw_Proc  :: #type proc "c" (win_id: u32, focused: bool)
Window_Input_Proc :: #type proc "c" (win_id: u32, ch: u8)

window_draw_cb:  Window_Draw_Proc  = nil
window_input_cb: Window_Input_Proc = nil

Window :: struct {
    x, y:        u32,
    w, h:        u32,
    title:       string,
    bg_color:    u32,
    win_id:      u32,
    minimized:   bool,
    is_dragging: bool,
    drag_off_x:  u32,
    drag_off_y:  u32,
    drag_neg_x:  bool,
    drag_neg_y:  bool,
}

WindowManager :: struct {
    windows:  [MAX_WINDOWS]Window,
    count:    u32,
    next_id:  u32,
}

wm: WindowManager

wm_add_window :: proc "c" (w: Window) -> u32 {
    if wm.count >= MAX_WINDOWS { return 0 }
    wm.next_id += 1
    new_win        := w
    new_win.win_id  = wm.next_id
    new_win.minimized = false
    wm.windows[wm.count] = new_win
    wm.count += 1
    return wm.next_id
}

wm_remove_by_index :: proc "c" (index: u32) {
    if index >= wm.count { return }
    i := index
    for i < wm.count - 1 {
        wm.windows[i] = wm.windows[i + 1]
        i += 1
    }
    wm.count -= 1
}

wm_bring_to_front :: proc "c" (index: u32) {
    if index >= wm.count { return }
    w := wm.windows[index]
    i := index
    for i < wm.count - 1 {
        wm.windows[i] = wm.windows[i + 1]
        i += 1
    }
    wm.windows[wm.count - 1] = w
}

wm_find_by_id :: proc "c" (id: u32) -> ^Window {
    if id == 0 { return nil }
    i := u32(0)
    for i < wm.count {
        if wm.windows[i].win_id == id { return &wm.windows[i] }
        i += 1
    }
    return nil
}

wm_index_of_id :: proc "c" (id: u32) -> i32 {
    i := u32(0)
    for i < wm.count {
        if wm.windows[i].win_id == id { return i32(i) }
        i += 1
    }
    return -1
}

wm_focused_id :: proc "c" () -> u32 {
    // Topmost non-minimized window.
    i := i32(wm.count) - 1
    for i >= 0 {
        if !wm.windows[i].minimized { return wm.windows[i].win_id }
        i -= 1
    }
    return 0
}

wm_minimize :: proc "c" (index: u32) {
    if index >= wm.count { return }
    wm.windows[index].minimized = true
    wm.windows[index].is_dragging = false
}

wm_restore :: proc "c" (id: u32) {
    idx := wm_index_of_id(id)
    if idx < 0 { return }
    wm.windows[idx].minimized = false
    wm_bring_to_front(u32(idx))
}

wm_pt_in_rect :: proc "c" (px, py, rx, ry, rw, rh: u32) -> bool {
    return px >= rx && px < rx + rw && py >= ry && py < ry + rh
}

// Close button rect (right edge).
wm_close_rect :: proc "c" (w: ^Window, ox, oy, ow, oh: ^u32) {
    ox^ = w.x + w.w - CLOSE_BTN_W - 4
    oy^ = w.y + 4
    ow^ = CLOSE_BTN_W
    oh^ = CLOSE_BTN_H
}

// Minimize button rect (left of close).
wm_min_rect :: proc "c" (w: ^Window, ox, oy, ow, oh: ^u32) {
    ox^ = w.x + w.w - CLOSE_BTN_W - MIN_BTN_W - 8
    oy^ = w.y + 4
    ow^ = MIN_BTN_W
    oh^ = MIN_BTN_H
}

wm_hit_titlebar :: proc "c" (mx, my: u32) -> i32 {
    i := i32(wm.count) - 1
    for i >= 0 {
        w := &wm.windows[i]
        if w.minimized { i -= 1; continue }
        if wm_pt_in_rect(mx, my, w.x, w.y, w.w, TITLEBAR_H) { return i }
        i -= 1
    }
    return -1
}

wm_hit_close :: proc "c" (mx, my: u32) -> i32 {
    i := i32(wm.count) - 1
    for i >= 0 {
        w := &wm.windows[i]
        if w.minimized { i -= 1; continue }
        ox, oy, ow, oh: u32
        wm_close_rect(w, &ox, &oy, &ow, &oh)
        if wm_pt_in_rect(mx, my, ox, oy, ow, oh) { return i }
        i -= 1
    }
    return -1
}

wm_hit_min :: proc "c" (mx, my: u32) -> i32 {
    i := i32(wm.count) - 1
    for i >= 0 {
        w := &wm.windows[i]
        if w.minimized { i -= 1; continue }
        ox, oy, ow, oh: u32
        wm_min_rect(w, &ox, &oy, &ow, &oh)
        if wm_pt_in_rect(mx, my, ox, oy, ow, oh) { return i }
        i -= 1
    }
    return -1
}

wm_hit_body :: proc "c" (mx, my: u32) -> i32 {
    i := i32(wm.count) - 1
    for i >= 0 {
        w := &wm.windows[i]
        if w.minimized { i -= 1; continue }
        if wm_pt_in_rect(mx, my, w.x, w.y + TITLEBAR_H, w.w, w.h - TITLEBAR_H) { return i }
        i -= 1
    }
    return -1
}

wm_mouse_down :: proc "c" (mx, my: u32) {
    idx := wm_hit_close(mx, my)
    if idx >= 0 { wm_remove_by_index(u32(idx)); return }

    idx = wm_hit_min(mx, my)
    if idx >= 0 { wm_minimize(u32(idx)); return }

    // Titlebar: start dragging.
    idx = wm_hit_titlebar(mx, my)
    if idx >= 0 {
        wm_bring_to_front(u32(idx))
        w := &wm.windows[wm.count - 1]
        w.is_dragging = true
        if mx >= w.x { w.drag_off_x = mx - w.x; w.drag_neg_x = false
        } else        { w.drag_off_x = w.x - mx; w.drag_neg_x = true }
        if my >= w.y { w.drag_off_y = my - w.y; w.drag_neg_y = false
        } else        { w.drag_off_y = w.y - my; w.drag_neg_y = true }
        return
    }

    // Body: focus.
    idx = wm_hit_body(mx, my)
    if idx >= 0 { wm_bring_to_front(u32(idx)) }
}

wm_mouse_up :: proc "c" () {
    i := u32(0)
    for i < wm.count { wm.windows[i].is_dragging = false; i += 1 }
}

wm_mouse_move :: proc "c" (mx, my: u32) {
    i := u32(0)
    for i < wm.count {
        w := &wm.windows[i]
        if w.is_dragging {
            if !w.drag_neg_x {
                if mx >= w.drag_off_x { w.x = mx - w.drag_off_x } else { w.x = 0 }
            } else { w.x = mx + w.drag_off_x }
            if !w.drag_neg_y {
                if my >= w.drag_off_y { w.y = my - w.drag_off_y } else { w.y = 0 }
            } else { w.y = my + w.drag_off_y }
            // Keep the window above the taskbar.
            max_y := fb.height - TASKBAR_H - w.h
            if w.x + w.w > fb.width  { w.x = fb.width - w.w }
            if w.y > max_y           { w.y = max_y }
        }
        i += 1
    }
}

wm_dispatch_key :: proc "c" (ch: u8) {
    if window_input_cb == nil || wm.count == 0 { return }
    fid := wm_focused_id()
    if fid != 0 { window_input_cb(fid, ch) }
}

wm_draw_window :: proc "c" (w: ^Window, focused: bool) {
    if w.minimized { return }

    fill_rect(w.x + 4, w.y + 4, w.w, w.h, 0x000000)
    fill_rect(w.x, w.y, w.w, w.h, COL_PANEL)
    draw_border(w.x, w.y, w.w, w.h, BORDER_W, COL_BORDER)
    tb_color : u32 = COL_TITLEBAR if focused else COL_PANEL
    fill_rect(w.x, w.y, w.w, TITLEBAR_H, tb_color)
    fill_rect(w.x, w.y + TITLEBAR_H - 1, w.w, 1, COL_BORDER)
    draw_string(w.title, w.x + 8, w.y + 6, COL_TEXT, 1)

    mx, my, mw, mh: u32
    wm_min_rect(w, &mx, &my, &mw, &mh)
    fill_rect(mx, my, mw, mh, 0x2d6cdf)
    draw_border(mx, my, mw, mh, 1, 0x4f9dff)
    fill_rect(mx + 3, my + mh - 5, mw - 6, 2, 0xffffff)

    cx, cy, cw, ch_: u32
    wm_close_rect(w, &cx, &cy, &cw, &ch_)
    fill_rect(cx, cy, cw, ch_, 0xc0392b)
    draw_border(cx, cy, cw, ch_, 1, 0xff6b6b)
    draw_string("X", cx + 4, cy + 4, 0xffffff, 1)

    fill_rect(
        w.x + BORDER_W, w.y + TITLEBAR_H,
        w.w - BORDER_W * 2, w.h - TITLEBAR_H - BORDER_W,
        w.bg_color,
    )

    if window_draw_cb != nil { window_draw_cb(w.win_id, focused) }
}

wm_draw :: proc "c" () {
    i := u32(0)
    for i < wm.count {
        focused := (i == wm.count - 1) || 
                   (wm.windows[i].win_id == wm_focused_id())
        wm_draw_window(&wm.windows[i], focused)
        i += 1
    }
}