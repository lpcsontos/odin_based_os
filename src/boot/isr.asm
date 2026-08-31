extern interrupt_handler
global idt_init

section .text
bits 64

%macro ISR_NOERR 1
isr_stub_%1:
    push 0
    push %1
    jmp  isr_common
%endmacro

%macro ISR_ERR 1
isr_stub_%1:
    push %1
    jmp  isr_common
%endmacro

isr_common:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push rbp
    push r8
    push r9
    push r10
    push r11
    push r12
    push r13
    push r14
    push r15

    cld
    mov  rdi, rsp
    call interrupt_handler

    pop r15
    pop r14
    pop r13
    pop r12
    pop r11
    pop r10
    pop r9
    pop r8
    pop rbp
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax

    add rsp, 16
    iretq

%assign i 0
%rep 48
  %if i==8 || i==10 || i==11 || i==12 || i==13 || i==14 || i==17 || i==21
    ISR_ERR i
  %else
    ISR_NOERR i
  %endif
  %assign i i+1
%endrep

idt_init:
    mov al, 0x11
    out 0x20, al
    out 0xA0, al
    mov al, 32
    out 0x21, al
    mov al, 40
    out 0xA1, al
    mov al, 0x04
    out 0x21, al
    mov al, 0x02
    out 0xA1, al
    mov al, 0x01
    out 0x21, al
    out 0xA1, al
    mov al, 0xF8        ; master mask: enable IRQ0 (PIT), IRQ1 (kbd), IRQ2 (cascade)
    out 0x21, al
    mov al, 0xEF        ; slave mask: enable IRQ12 (PS/2 mouse)
    out 0xA1, al

    mov rsi, idt_stub_table
    mov rdi, idt
    mov rcx, 48
.fill:
    mov rax, [rsi]
    mov word  [rdi+0], ax
    mov word  [rdi+2], 0x08
    mov byte  [rdi+4], 0
    mov byte  [rdi+5], 0x8E
    shr rax, 16
    mov word  [rdi+6], ax
    shr rax, 16
    mov dword [rdi+8], eax
    mov dword [rdi+12], 0
    add rsi, 8
    add rdi, 16
    loop .fill

    lidt [idt_pointer]
    ret

section .rodata
align 8
idt_stub_table:
%assign i 0
%rep 48
    dq isr_stub_ %+ i
  %assign i i+1
%endrep

align 8
idt_pointer:
    dw 256*16 - 1
    dq idt

section .bss
align 16
idt:
    resb 256*16
