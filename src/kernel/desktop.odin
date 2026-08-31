package kernel

import "pkg:video"

ICON_W       :: u32(56)
ICON_H       :: u32(56)
ICON_LABEL_H :: u32(14)
ICON_TOTAL_H :: ICON_H + ICON_LABEL_H + 4

// Icon kind selects how it is drawn.
Icon_Type :: enum u8 {
    Terminal,
}

DesktopIcon :: struct {
    x, y:     u32,
    label:    string,
    kind:     Icon_Type,
    on_click: Icon_Click_Proc,
}

Icon_Click_Proc :: #type proc "c" ()

MAX_ICONS  :: 16
icons:      [MAX_ICONS]DesktopIcon
icon_count: u32

desktop_add_icon :: proc "c" (x, y: u32, label: string, kind: Icon_Type, on_click: Icon_Click_Proc) {
    if icon_count >= MAX_ICONS { return }
    icons[icon_count] = DesktopIcon{x = x, y = y, label = label, kind = kind, on_click = on_click}
    icon_count += 1
}

draw_icon_terminal :: proc "c" (ic: ^DesktopIcon) {
    video.fill_rect(ic.x + 8,  ic.y + 16, 10, 2, 0x6be675)
    video.fill_rect(ic.x + 11, ic.y + 22, 10, 2, 0x6be675)
    video.fill_rect(ic.x + 22, ic.y + 34, 14, 2, 0x6be675)
}

draw_desktop_icons :: proc "c" () {
    i := u32(0)
    for i < icon_count {
        ic := &icons[i]

        video.fill_rect(ic.x, ic.y, ICON_W, ICON_H, 0x1a2535)
        video.draw_border(ic.x, ic.y, ICON_W, ICON_H, 1, video.COL_BORDER)

        switch ic.kind {
        case .Terminal:
            draw_icon_terminal(ic)
        }

        // Center the label under the icon.
        label_len := u32(len(ic.label))
        label_x   := ic.x + ICON_W / 2
        if label_len * 8 / 2 < label_x {
            label_x -= label_len * 8 / 2
        } else {
            label_x = ic.x
        }
        video.draw_string(ic.label, label_x, ic.y + ICON_H + 3, video.COL_TEXT, 1)

        i += 1
    }
}

desktop_icon_click :: proc "c" (mx, my: i32) -> bool {
    if my < 0 { return false }
    i := u32(0)
    for i < icon_count {
        ic := &icons[i]
        if u32(mx) >= ic.x && u32(mx) < ic.x + ICON_W &&
           u32(my) >= ic.y && u32(my) < ic.y + ICON_TOTAL_H {

            j := u32(0)
            covered := false
            for j < video.wm.count {
                w := &video.wm.windows[j]
                if !w.minimized &&
                   video.wm_pt_in_rect(u32(mx), u32(my), w.x, w.y, w.w, w.h) {
                    covered = true
                    break
                }
                j += 1
            }

            if !covered && ic.on_click != nil {
                ic.on_click()
                return true
            }
        }
        i += 1
    }
    return false
}
