package core

import "base:runtime"

// Plain loops; the LLVM backend lowers these to rep movs/stos.

memcpy64 :: proc "c" (dst, src: rawptr, count: uintptr) {
    d := cast([^]u64)dst
    s := cast([^]u64)src
    for i in 0 ..< count {
        d[i] = s[i]
    }
}

memcpy_fast :: proc "c" (dst, src: rawptr, bytes: uintptr) {
    d := cast([^]u8)dst
    s := cast([^]u8)src
    for i in 0 ..< bytes {
        d[i] = s[i]
    }
}

memset32 :: proc "c" (dst: rawptr, value: u32, count: u32) {
    d := cast([^]u32)dst
    for i in 0 ..< count {
        d[i] = value
    }
}

memset :: proc "c" (dst: rawptr, value: u8, count: int) {
    d := cast([^]u8)dst
    for i in 0 ..< count {
        d[i] = value
    }
}

memcpy :: proc "c" (dst, src: rawptr, len: int) {
    if len <= 0 { return }
    memcpy_fast(dst, src, uintptr(len))
}

// Bump allocator: hands out aligned blocks from one region, never frees.

heap_start: uintptr
heap_next:  uintptr
heap_end:   uintptr

heap_init :: proc "c" (base: uintptr, size: uintptr) {
    heap_start = base
    heap_next  = base
    heap_end   = base + size
}

heap_alloc :: proc "c" (size: int, align: int = 16) -> rawptr {
    a       := uintptr(align)
    aligned := (heap_next + (a - 1)) & ~(a - 1)
    if aligned + uintptr(size) > heap_end {
        return nil
    }
    heap_next = aligned + uintptr(size)
    return cast(rawptr)aligned
}

heap_allocator_proc :: proc(
    allocator_data: rawptr,
    mode:           runtime.Allocator_Mode,
    size, alignment: int,
    old_memory: rawptr, old_size: int,
    location := #caller_location,
) -> ([]byte, runtime.Allocator_Error) {
    #partial switch mode {
    case .Alloc:
        p := heap_alloc(size, alignment)
        if p == nil { return nil, .Out_Of_Memory }
        memset(p, 0, size)
        return (cast([^]byte)p)[:size], .None

    case .Free, .Free_All:
        return nil, .None

    case .Resize:
        p := heap_alloc(size, alignment)
        if p == nil { return nil, .Out_Of_Memory }
        if old_memory != nil && old_size > 0 {
            n := old_size if old_size < size else size
            memcpy(p, old_memory, n)
        }
        return (cast([^]byte)p)[:size], .None

    case .Query_Features, .Query_Info:
        return nil, .None

    case:
        p := heap_alloc(size, alignment)
        if p == nil { return nil, .Out_Of_Memory }
        return (cast([^]byte)p)[:size], .None
    }
}

heap_allocator :: proc() -> runtime.Allocator {
    return runtime.Allocator{
        procedure = heap_allocator_proc,
        data      = nil,
    }
}