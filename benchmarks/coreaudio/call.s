// AAPCS64 to the tagged Moi stack ABI for process(state, block).
// The harness has a single non-reentrant producer and a private state.
    .text
    .globl _moiProcess
    .p2align 2
_moiProcess:
    stp x28, x30, [sp, #-16]!
    adrp x28, _mois_state@PAGE
    add x28, x28, _mois_state@PAGEOFF
    mov x9, #1
    stp x0, x9, [sp, #-16]!
    stp x1, x9, [sp, #-16]!
    bl _mois_fn_0
    add sp, sp, #32
    ldp x28, x30, [sp], #16
    ret

// Heap.countLive updates peak bytes even when a block is freed immediately.
// This state belongs exclusively to the kernel, including the warm-up.
    .globl _moiPeakBytes
    .p2align 2
_moiPeakBytes:
    adrp x9, _mois_state@PAGE
    add x9, x9, _mois_state@PAGEOFF
    ldr x0, [x9, #104]
    ret
