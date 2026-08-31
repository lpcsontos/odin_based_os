package drivers

import "pkg:video"

// The cursor is drawn on top of the freshly-rendered backbuffer each frame,
// just before present(); the full-screen redraw erases the previous one, so no
// save/restore is needed.

CURSOR_W :: i32(8)
CURSOR_H :: i32(12)

CURSOR_MASK := [CURSOR_H][CURSOR_W]u8{
    {1, 0, 0, 0, 0, 0, 0, 0},
    {1, 1, 0, 0, 0, 0, 0, 0},
    {1, 1, 1, 0, 0, 0, 0, 0},
    {1, 1, 1, 1, 0, 0, 0, 0},
    {1, 1, 1, 1, 1, 0, 0, 0},
    {1, 1, 1, 1, 1, 1, 0, 0},
    {1, 1, 1, 1, 1, 0, 0, 0},
    {1, 1, 0, 1, 1, 0, 0, 0},
    {1, 0, 0, 0, 1, 1, 0, 0},
    {0, 0, 0, 0, 1, 1, 0, 0},
    {0, 0, 0, 0, 0, 1, 1, 0},
    {0, 0, 0, 0, 0, 0, 0, 0},
}

cursor_show :: proc "c" (mx, my: i32, color: u32) {
    for j in 0 ..< CURSOR_H {
        for i in 0 ..< CURSOR_W {
            if CURSOR_MASK[j][i] == 0 { continue }
            x := mx + i
            y := my + j
            if x >= 0 && x < i32(video.fb.width) && y >= 0 && y < i32(video.fb.height) {
                video.put_pixel(u32(x), u32(y), color)
            }
        }
    }
}
