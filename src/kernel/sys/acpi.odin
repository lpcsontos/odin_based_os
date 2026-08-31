package sys

import "pkg:core"

RSDPDescriptor20 :: struct {
    signature:         [8]u8,
    checksum:          u8,
    oem_id:            [6]u8,
    revision:          u8,
    rsdt_address:      u32,
    length:            u32,
    xsdt_address:      u64,
    extended_checksum: u8,
    reserved:          [3]u8,
}

ACPISDTHeader :: struct {
    signature:        [4]u8,
    length:           u32,
    revision:         u8,
    checksum:         u8,
    oem_id:           [6]u8,
    oem_table_id:     [8]u8,
    oem_revision:     u32,
    creator_id:       u32,
    creator_revision: u32,
}

FADT :: struct {
    header:          ACPISDTHeader,
    firmware_ctrl:   u32,
    dsdt:            u32,
    reserved:        u8,
    preferred_pm_profile: u8,
    sci_int:         u16,
    smi_cmd:         u32,
    acpi_enable:     u8,
    acpi_disable:    u8,
    s4bios_req:      u8,
    pstate_cnt:      u8,
    pm1a_evt_blk:    u32,
    pm1b_evt_blk:    u32,
    pm1a_cnt_blk:    u32,
    pm1b_cnt_blk:    u32,
    pm2_cnt_blk:     u32,
    pm_tmr_blk:      u32,
    gpe0_blk:        u32,
    gpe1_blk:        u32,
    pm1_evt_len:     u8,
    pm1_cnt_len:     u8,
    pm2_cnt_len:     u8,
    pm_tmr_len:      u8,
    gpe0_blk_len:    u8,
    gpe1_blk_len:    u8,
    gpe1_base:       u8,
    cst_cnt:         u8,
    p_lvl2_lat:      u16,
    p_lvl3_lat:      u16,
    flush_size:      u16,
    flush_stride:    u16,
    duty_offset:     u8,
    duty_width:      u8,
    day_alrm:        u8,
    mon_alrm:        u8,
    century:         u8,
    iapc_boot_arch:  u16,
    reserved2:       u8,
    flags:           u32,
}

acpi_checksum_ok :: proc "c" (ptr: ^u8, length: u32) -> bool {
    p := cast([^]u8)ptr
    sum := u32(0)
    i := u32(0)
    for i < length {
        sum += u32(p[i])
        i += 1
    }
    return (sum & 0xFF) == 0
}

// Scan the BIOS area for the RSDP.
find_rsdp :: proc "c" () -> ^RSDPDescriptor20 {
    base := uintptr(0xE0000)
    end  := uintptr(0x100000)

    addr := base
    for addr < end {
        sig := cast([^]u8)addr
        if sig[0] == 'R' && sig[1] == 'S' && sig[2] == 'D' && sig[3] == ' ' &&
           sig[4] == 'P' && sig[5] == 'T' && sig[6] == 'R' && sig[7] == ' ' {

            rsdp := cast(^RSDPDescriptor20)addr
            if acpi_checksum_ok(cast(^u8)addr, 20) {
                return rsdp
            }
        }
        addr += 16
    }
    return nil
}

// Find the FADT among the RSDT entries.
find_fadt :: proc "c" (rsdp: ^RSDPDescriptor20) -> ^FADT {
    if rsdp.rsdt_address == 0 {
        return nil
    }

    rsdt := cast(^ACPISDTHeader)(uintptr(rsdp.rsdt_address))
    if rsdt == nil {
        return nil
    }

    if rsdt.length < 36 {
        return nil
    }

    entries := (rsdt.length - 36) / 4
    table_ptr := cast([^]u32)(uintptr(rsdt) + 36)

    i := u32(0)
    for i < entries {
        addr := table_ptr[i]
        if addr == 0 {
            i += 1
            continue
        }
        hdr := cast(^ACPISDTHeader)(uintptr(addr))
        if hdr.signature[0] == 'F' &&
           hdr.signature[1] == 'A' &&
           hdr.signature[2] == 'C' &&
           hdr.signature[3] == 'P' {
            return cast(^FADT)hdr
        }
        i += 1
    }
    return nil
}

shutdown_acpi :: proc "c" () {
    rsdp := find_rsdp()
    if rsdp == nil {
        // No ACPI: fall back to the QEMU shutdown ports.
        core.outw(0x604, 0x2000)
        core.outw(0xB004, 0x2000)
        core.outw(0x4004, 0x2000)
        for { core.halt() }
    }

    fadt := find_fadt(rsdp)
    if fadt == nil || fadt.pm1a_cnt_blk == 0 {
        // ACPI unusable: fall back to the QEMU shutdown ports.
        core.outw(0x604, 0x2000)
        core.outw(0xB004, 0x2000)
        core.outw(0x4004, 0x2000)
        for { core.halt() }
    }

    pm1a := fadt.pm1a_cnt_blk

    // Generic S5 sleep type (works on many machines, not guaranteed).
    SLP_TYP_S5 := u16(0x1C00)
    SLP_EN     := u16(1 << 13)

    core.outw(u16(pm1a), SLP_TYP_S5 | SLP_EN)

    for { core.halt() }
}
