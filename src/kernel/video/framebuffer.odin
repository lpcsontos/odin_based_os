package video

import "pkg:core"

Framebuffer :: struct {
    addr:   uintptr,
    pitch:  u32,
    width:  u32,
    height: u32,
    bpp:    u32,
}

render_target: uintptr
backbuffer:    uintptr

COL_BG       :: 0x0e1726
COL_PANEL    :: 0x16213a
COL_TITLEBAR :: 0x2d6cdf
COL_BORDER   :: 0x4f9dff
COL_TEXT     :: 0xe6edf7
COL_SUBTLE   :: 0x9fb3c8
COL_ACCENT   :: 0x6be675

fb: Framebuffer

// Copy the whole backbuffer to VRAM. No-op when rendering straight to VRAM.
present :: proc "c" () {
    if backbuffer == 0 || render_target != backbuffer { return }

    line_bytes := uintptr(fb.pitch)
    for y in 0 ..< fb.height {
        src_line := backbuffer + uintptr(y) * line_bytes
        dst_line := fb.addr     + uintptr(y) * line_bytes

        q := line_bytes / 8
        r := line_bytes % 8
        if q > 0 {
            core.memcpy64(cast(rawptr)(dst_line), cast(rawptr)(src_line), q)
        }
        if r > 0 {
            core.memcpy_fast(cast(rawptr)(dst_line + q*8), cast(rawptr)(src_line + q*8), r)
        }
    }
}


put_pixel :: proc "c" (x, y, color: u32) {
    if x >= fb.width || y >= fb.height { return }
    offset := uintptr(y) * uintptr(fb.pitch) + uintptr(x) * 4
    p := cast(^u32)(render_target + offset)
    p^ = color
}

fill_rect :: proc "c" (x, y, w, h, color: u32) {
    xx := x; yy := y; ww := w; hh := h
    if xx >= fb.width || yy >= fb.height { return }
    if xx + ww > fb.width  { ww = fb.width  - xx }
    if yy + hh > fb.height { hh = fb.height - yy }
    if ww == 0 || hh == 0 { return }

    for row in 0 ..< hh {
        row_off := uintptr(yy + row) * uintptr(fb.pitch)
        line    := cast(rawptr)(render_target + row_off + uintptr(xx) * 4)
        core.memset32(line, color, ww)
    }
}


clear :: proc "c" (color: u32) {
    fill_rect(0, 0, fb.width, fb.height, color)
}

draw_border :: proc "c" (x, y, w, h, thickness, color: u32) {
    fill_rect(x, y, w, thickness, color)
    fill_rect(x, y + h - thickness, w, thickness, color)
    fill_rect(x, y, thickness, h, color)
    fill_rect(x + w - thickness, y, thickness, h, color)
}

// 8x8 glyph; scale==1 takes a fast per-row path, larger scales use fill_rect.
draw_char :: proc "c" (c: u8, x, y, fg, scale: u32) {
    idx := u32(c)
    if idx >= 128 { idx = 0 }

    bx := u32(x)
    by := u32(y)
    color := u32(fg)

    if scale == 1 {
        for row := u32(0); row < 8; row += 1 {
            bits := FONT8X8[idx][row]
            row_offset := uintptr(by + row) * uintptr(fb.pitch)
            dst := cast([^]u32)(render_target + row_offset)
            for col := u32(0); col < 8; col += 1 {
                if ((bits >> col) & 1) == 1 {
                    dst[bx + col] = color
                }
            }
        }
    } else {
        for row := u32(0); row < 8; row += 1 {
            bits := FONT8X8[idx][row]
            for col := u32(0); col < 8; col += 1 {
                if ((bits >> col) & 1) == 1 {
                    fill_rect(bx + col*scale, by + row*scale, scale, scale, color)
                }
            }
        }
    }
}

draw_char16 :: proc "c" (ch: u8, x, y: u32, color: u32) {
    idx := u32(ch)
    if idx >= 128 { idx = 0 }
    glyph := FONT8X16[idx]
    pitch_bytes := fb.pitch
    base_x := x
    for row := u32(0); row < 16; row += 1 {
        bits := glyph[row]
        row_offset := uintptr(y + row) * uintptr(pitch_bytes)
        dst := cast([^]u32)(render_target + row_offset)
        for col := u32(0); col < 8; col += 1 {
            if ((bits >> col) & 1) == 1 {
                dst[base_x + col] = color
            }
        }
    }
}

draw_string :: proc "c" (s: string, x, y, fg, scale: u32) {
    cx := x; cy := y
    for i in 0 ..< len(s) {
        ch := s[i]
        if ch == '\n' { cx = x; cy += 10 * scale; continue }
        draw_char(ch, cx, cy, fg, scale)
        cx += 8 * scale
    }
}
