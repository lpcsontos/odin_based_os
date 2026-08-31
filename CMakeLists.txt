cmake_minimum_required(VERSION 3.20)
project(odin_os LANGUAGES NONE)

find_program(ODIN_EXECUTABLE   odin)
find_program(NASM_EXECUTABLE   nasm)
find_program(LD_EXECUTABLE     ld)
find_program(GRUB_MKRESCUE     grub-mkrescue)
find_program(PNMTOPNG          pnmtopng)
set(QEMU "qemu-system-x86_64" CACHE STRING "QEMU executable")

foreach(_t ODIN_EXECUTABLE NASM_EXECUTABLE LD_EXECUTABLE GRUB_MKRESCUE)
  if(NOT ${_t})
    message(FATAL_ERROR "Required tool not found: ${_t}.")
  endif()
endforeach()

set(BOOT    ${CMAKE_SOURCE_DIR}/src/boot)
set(KERNEL  ${CMAKE_SOURCE_DIR}/src/kernel)
set(TARGETS ${CMAKE_SOURCE_DIR}/targets)
set(BUILD   ${CMAKE_BINARY_DIR})

set(KERNEL_BIN ${BUILD}/kernel.bin)
set(ISO        ${BUILD}/os.iso)

set(ODIN_FLAGS -build-mode:obj -target:freestanding_amd64_sysv
               -no-crt -no-bounds-check -disable-assert -default-to-nil-allocator
               -disable-red-zone -collection:pkg=${KERNEL})
set(LDFLAGS "-n -m elf_x86_64 -z noexecstack --no-warn-rwx-segments")

# ----------------------------------------------------------------
# ASM
# ----------------------------------------------------------------
set(ASM_SOURCES header.asm main.asm main64.asm isr.asm)
set(ASM_OBJECTS "")
foreach(_a ${ASM_SOURCES})
  get_filename_component(_name ${_a} NAME_WE)
  set(_obj ${BUILD}/${_name}.o)
  add_custom_command(
    OUTPUT  ${_obj}
    COMMAND ${NASM_EXECUTABLE} -f elf64 ${BOOT}/${_a} -o ${_obj}
    DEPENDS ${BOOT}/${_a}
    COMMENT "NASM  ${_a}"
    VERBATIM)
  list(APPEND ASM_OBJECTS ${_obj})
endforeach()

# ----------------------------------------------------------------
# Odin kernel
# ----------------------------------------------------------------
file(GLOB_RECURSE ODIN_SOURCES CONFIGURE_DEPENDS ${KERNEL}/*.odin)
add_custom_command(
  OUTPUT  ${BUILD}/odin.stamp
  COMMAND ${ODIN_EXECUTABLE} build ${KERNEL} ${ODIN_FLAGS} -out:${BUILD}/kernel.o
  COMMAND ${CMAKE_COMMAND} -E touch ${BUILD}/odin.stamp
  DEPENDS ${ODIN_SOURCES}
  COMMENT "ODIN  kernel"
  VERBATIM)

# ----------------------------------------------------------------
# Linkelés
# ----------------------------------------------------------------
set(ALL_LINK_OBJECTS ${ASM_OBJECTS})

string(REPLACE ";" " " ALL_OBJECTS_STR "${ALL_LINK_OBJECTS}")

add_custom_command(
  OUTPUT  ${KERNEL_BIN}
  COMMAND sh -c "${LD_EXECUTABLE} ${LDFLAGS} -T '${TARGETS}/linker.ld' -o '${KERNEL_BIN}' ${ALL_OBJECTS_STR} '${BUILD}'/kernel-*.o"
  DEPENDS ${ALL_LINK_OBJECTS} ${BUILD}/odin.stamp ${TARGETS}/linker.ld
  COMMENT "LD    kernel.bin"
  VERBATIM)

# ----------------------------------------------------------------
# ISO
# ----------------------------------------------------------------
set(ISO_DEPS ${KERNEL_BIN} ${TARGETS}/grub.cfg)

add_custom_command(
  OUTPUT  ${ISO}
  COMMAND ${CMAKE_COMMAND} -E make_directory ${BUILD}/iso/boot/grub
  COMMAND ${CMAKE_COMMAND} -E copy ${KERNEL_BIN} ${BUILD}/iso/boot/kernel.bin
  COMMAND ${CMAKE_COMMAND} -E copy ${TARGETS}/grub.cfg ${BUILD}/iso/boot/grub/grub.cfg
  COMMAND ${GRUB_MKRESCUE} -o ${ISO} ${BUILD}/iso
  DEPENDS ${ISO_DEPS}
  COMMENT "GRUB  os.iso"
  VERBATIM)

add_custom_target(iso ALL DEPENDS ${ISO})

add_custom_target(run
  COMMAND ${QEMU} -cdrom ${ISO} -vga std -m 256 -machine accel=kvm:tcg
  DEPENDS ${ISO}
  USES_TERMINAL VERBATIM)

if(PNMTOPNG)
  add_custom_target(screenshot
    COMMAND sh -c "( sleep 8; printf 'screendump ${BUILD}/shot.ppm\\n'; sleep 2; printf 'quit\\n' ) | timeout 40 ${QEMU} -cdrom '${ISO}' -vga std -m 256 -display none -monitor stdio -no-reboot && ${PNMTOPNG} '${BUILD}/shot.ppm' > '${BUILD}/shot.png' && echo 'wrote ${BUILD}/shot.png'"
    DEPENDS ${ISO}
    USES_TERMINAL VERBATIM)
endif()

set(USB_DEVICE "" CACHE STRING "Cel USB-eszkoz")
set(USB_IMG ${BUILD}/odin-os-usb.img)

if(USB_DEVICE STREQUAL "")
  add_custom_target(usb
    COMMAND ${CMAKE_COMMAND} -E copy ${ISO} ${USB_IMG}
    COMMAND ${CMAKE_COMMAND} -E echo "USB-kep kesz: ${USB_IMG}"
    DEPENDS ${ISO}
    USES_TERMINAL VERBATIM)
else()
  add_custom_target(usb
    COMMAND ${CMAKE_COMMAND} -E copy ${ISO} ${USB_IMG}
    COMMAND sh -c "sleep 5 && sudo dd if='${USB_IMG}' of='${USB_DEVICE}' bs=4M status=progress conv=fsync && sync"
    DEPENDS ${ISO}
    USES_TERMINAL VERBATIM)
endif()
