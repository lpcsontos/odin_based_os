package kernel

import "pkg:core"
import "pkg:video"
import "pkg:sys"

// Bottom taskbar: shutdown button plus a button per minimized window.

TBAR_BTN_W   :: u32(120)
TBAR_BTN_H   :: u32(28)
TBAR_BTN_PAD :: u32(6)
TBAR_BTN_Y   :: u32(6)

SHUT_BTN_W :: u32(110)

taskbar_y :: proc "c" () -> u32 {
    return video.fb.height - video.TASKBAR_H
}

draw_taskbar :: proc "c" () {
    ty := taskbar_y()
    tw := video.fb.width

    video.fill_rect(0, ty, tw, video.TASKBAR_H, 0x0d1117)
    video.fill_rect(0, ty, tw, 1, video.COL_BORDER)

    sx := u32(8)
    sy := ty + TBAR_BTN_Y
    video.fill_rect(sx, sy, SHUT_BTN_W, TBAR_BTN_H, 0xc81e3a)
    video.draw_border(sx, sy, SHUT_BTN_W, TBAR_BTN_H, 1, 0xff6b81)
    video.draw_string("SHUTDOWN", sx + 14, sy + 10, 0xffffff, 1)

    btn_x := sx + SHUT_BTN_W + 12
    i := u32(0)
    for i < video.wm.count {
        w := &video.wm.windows[i]
        if w.minimized {
            by := ty + TBAR_BTN_Y
            video.fill_rect(btn_x, by, TBAR_BTN_W, TBAR_BTN_H, 0x16213a)
            video.draw_border(btn_x, by, TBAR_BTN_W, TBAR_BTN_H, 1, video.COL_BORDER)
            video.draw_string(w.title, btn_x + 6, by + 10, video.COL_TEXT, 1)
            btn_x += TBAR_BTN_W + TBAR_BTN_PAD
        }
        i += 1
    }
}

// Hit-test the shutdown button.
taskbar_shutdown_hit :: proc "c" (mx, my: i32) -> bool {
    ty := i32(taskbar_y())
    if my < ty { return false }
    sx := i32(8)
    sy := ty + i32(TBAR_BTN_Y)
    return mx >= sx && mx < sx + i32(SHUT_BTN_W) &&
           my >= sy && my < sy + i32(TBAR_BTN_H)
}

// Hit-test taskbar buttons; returns the window id or 0.
taskbar_minbtn_hit :: proc "c" (mx, my: i32) -> u32 {
    ty := i32(taskbar_y())
    if my < ty { return 0 }

    btn_x := i32(8 + SHUT_BTN_W + 12)
    i := u32(0)
    for i < video.wm.count {
        w := &video.wm.windows[i]
        if w.minimized {
            by := ty + i32(TBAR_BTN_Y)
            if mx >= btn_x && mx < btn_x + i32(TBAR_BTN_W) &&
               my >= by   && my < by + i32(TBAR_BTN_H) {
                return w.win_id
            }
            btn_x += i32(TBAR_BTN_W + TBAR_BTN_PAD)
        }
        i += 1
    }
    return 0
}

shutdown :: proc "c" () {
    /*
    core.outw(0x604, 0x2000)
    core.outw(0xB004, 0x2000)
    core.outw(0x4004, 0x2000)
    for { core.halt() }
    */
    sys.shutdown_acpi()
}
