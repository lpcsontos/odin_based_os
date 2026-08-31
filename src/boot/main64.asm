global long_mode_start
extern kernel_odin
extern multiboot_info_ptr
extern idt_init

section .text
bits 64
long_mode_start:
    mov ax, 0
    mov ss, ax
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax

    mov rax, cr0
    and ax, 0xFFFB
    or  ax, 0x2
    mov cr0, rax
    mov rax, cr4
    or  ax, (1 << 9) | (1 << 10)
    mov cr4, rax

    call idt_init

    mov edi, [multiboot_info_ptr]
    call kernel_odin

.hang:
    hlt
    jmp .hang
