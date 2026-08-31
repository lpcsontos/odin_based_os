package sys

import "pkg:video"

MB_TAG_END         :: 0
MB_TAG_MMAP        :: 6
MB_TAG_FRAMEBUFFER :: 8

parse_multiboot :: proc "c" (info_addr: u32) -> bool {
	base := uintptr(info_addr)
	tag := base + 8

	for {
		tag_type := (cast(^u32)tag)^
		tag_size := (cast(^u32)(tag + 4))^

		if tag_type == MB_TAG_END {
			break
		}

		if tag_type == MB_TAG_FRAMEBUFFER {
			video.fb.addr = uintptr((cast(^u64)(tag + 8))^)
			video.fb.pitch = (cast(^u32)(tag + 16))^
			video.fb.width = (cast(^u32)(tag + 20))^
			video.fb.height = (cast(^u32)(tag + 24))^
			video.fb.bpp = u32((cast(^u8)(tag + 28))^)
			video.render_target = video.fb.addr
			return true
		}

		tag += uintptr((tag_size + 7) & ~u32(7))
	}

	return false
}

MemRegion :: struct {
	base:   u64,
	length: u64,
	type:   u32,
}

mem_regions:      [32]MemRegion
mem_region_count: u32
mem_total_usable: u64

parse_memory_map :: proc "c" (info_addr: u32) {
	base := uintptr(info_addr)
	tag := base + 8
	mem_region_count = 0
	mem_total_usable = 0

	for {
		tag_type := (cast(^u32)tag)^
		tag_size := (cast(^u32)(tag + 4))^
		if tag_type == MB_TAG_END {
			break
		}
		if tag_type == MB_TAG_MMAP {
			entry_size := (cast(^u32)(tag + 8))^
			entry := tag + 16
			tag_limit := tag + uintptr(tag_size)
			for entry + uintptr(entry_size) <= tag_limit {
				e_base := (cast(^u64)(entry + 0))^
				e_len := (cast(^u64)(entry + 8))^
				e_type := (cast(^u32)(entry + 16))^
				if e_type == 1 {
					mem_total_usable += e_len
					if mem_region_count < 32 {
						mem_regions[mem_region_count] = MemRegion{e_base, e_len, e_type}
						mem_region_count += 1
					}
				}
				entry += uintptr(entry_size)
			}
		}
		tag += uintptr((tag_size + 7) & ~u32(7))
	}
}

MAPPED_LIMIT :: 0x100000000

pick_heap_region :: proc "c" (min_phys: u64) -> (base: uintptr, size: uintptr) {
	best_base: u64 = 0
	best_size: u64 = 0
	for i in 0 ..< mem_region_count {
		r := mem_regions[i]
		start := r.base
		end := r.base + r.length
		if start < min_phys {
			start = min_phys
		}
		if end > MAPPED_LIMIT {
			end = MAPPED_LIMIT
		}
		if end <= start {
			continue
		}
		sz := end - start
		if sz > best_size {
			best_size = sz
			best_base = start
		}
	}
	return uintptr(best_base), uintptr(best_size)
}
