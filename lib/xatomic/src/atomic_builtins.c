/*
 * atomic_builtins.c
 *
 * Minimal implementations of the GCC "__atomic_*" builtins that libstdc++
 * <atomic> emits for 32-bit `int` on Cortex-M0+ (armv6-M), which has no
 * lock-free atomic read-modify-write instructions.
 *
 * This file is the ONLY file in McuUnits that provides atomic-builtin
 * fallback implementations. It is compiled ONLY when the target architecture
 * lacks hardware atomic RMW instructions (armv6-M / Cortex-M0 / M0+), which
 * is decided by the CMake layer (see cmake/DetectAtomicSupport.cmake and
 * lib/xatomic/CMakeLists.txt). On every other architecture this file compiles
 * to an empty TU (guarded by __ARM_ARCH_6M__ below).
 *
 * Without this file, the project fails to link at the final step with:
 *   undefined reference to `__atomic_fetch_add_4'
 *   undefined reference to `__atomic_fetch_sub_4'
 * (see `XAtomicOps::ref()/deref()` in McuUnits' xatomic_cxx11.hpp, which call
 * std::atomic<int>::fetch_add()/fetch_sub() unconditionally, lowered by
 * libstdc++ to calls to these builtins -- see bits/atomic_base.h).
 *
 * Implementation strategy
 * ----------------------
 * Every operation performs a 32-bit load, modify and store inside a PRIMASK-based
 * critical section:
 *   1. save PRIMASK
 *   2. cpsid i        (mask interrupts)
 *   3. do the read-modify-write
 *   4. restore interrupts ONLY if we had masked them ourselves
 *      (i.e. the caller did not already mask them -- e.g. a FreeRTOS critical
 *      section, which uses cpsid i + uxCriticalNesting counter; an
 *      unconditional cpsie i here would break that outer critical section)
 *
 * The memory_order arguments are accepted for ABI compatibility but are
 * ignored: on a single-core M0+, a masked-interrupt critical section is
 * strictly stronger than any ordering the caller requested.
 *
 * Signatures
 * ----------
 * The signatures below match the ACTUAL call convention that the compiler
 * emits for these builtins on this target (verified by compiling a minimal
 * reproducer with the project's exact flags and disassembling the output):
 *
 *   __atomic_fetch_add_4/sub_4/and_4/or_4/xor_4/exchange_4:
 *       unsigned int f(volatile void *p, unsigned int value, int memory_order)
 *   __atomic_load_4:
 *       unsigned int f(const volatile void *p, int memory_order)
 *   __atomic_store_4:
 *       void f(volatile void *p, unsigned int value, int memory_order)
 *   __atomic_compare_exchange_4:  (5-arg, NOT the 6-arg sync-builtins.def form!)
 *       _Bool f(volatile void *ptr, void *expected, unsigned int desired,
 *               int success_memorder, int failure_memorder)
 *
 * The compare_exchange case deserves a note: sync-builtins.def declares the
 * 6-arg signature `_Bool (volatile void *, void *, unsigned int, _Bool, int, int)`
 * (i.e. including the `weak` flag).  HOWEVER the compiler always emits a
 * 5-arg call -- the `weak` flag is dropped at codegen (libstdc++ calls
 * `__atomic_compare_exchange_n(..., weak, ...)`, which the compiler lowers to a
 * call to `__atomic_compare_exchange_4` passing r0=ptr, r1=&expected, r2=desired,
 * r3=success_memorder, [sp+0]=failure_memorder).  A 6-arg callee would read r3 as
 * `weak` and [sp+0] as `success_memorder`, i.e. garbage.  So the 5-arg signature
 * is what must be implemented.  All other builtins match sync-builtins.def exactly.
 *
 * No CMSIS headers are used (CMake compiles this file with plain arm-none-eabi-gcc,
 * not the HAL build), so raw ARM instructions are used instead of the CMSIS
 * intrinsics __get_PRIMASK()/__disable_irq()/__enable_irq().
 */

/*
 * 宏隔离: 只在 armv6-M（Cortex-M0 / M0+）上编译回退实现。
 * 其他架构（armv7-M / armv7E-M / armv8-M 等）自带 LDREX/STREX 等硬件原子指令，
 * 文件退化为空 TU（仍可被链接，不提供任何符号，由编译器/libstdc++ 自带实现）。
 */
#if defined(__ARM_ARCH_6M__)

#include <stdint.h>
#include <stdbool.h>

/* Enter a critical section; returns the pre-section PRIMASK. */
static inline uint32_t critical_enter() {
    uint32_t saved = 0;
    __asm__ volatile("mrs %0, primask" : "=r"(saved) : : "memory");
    __asm__ volatile("cpsid i" : : : "memory");
    return saved;
}

/* Leave a critical section, restoring interrupts only if we masked them. */
static inline void critical_exit(uint32_t const saved_primask) {
    /* Restore only if the interrupt-mask bit was clear before we masked. */
    if (!(saved_primask & 1u))
    { __asm__ volatile("cpsie i" : : : "memory"); }
}

unsigned int __atomic_fetch_add_4(volatile void * const p,
    unsigned int const value, int)
{
    auto const saved = critical_enter();
    auto const q = (unsigned int *)p;
    auto const old = *q;
    *q = old + value;
    critical_exit(saved);
    return old;
}

unsigned int __atomic_fetch_sub_4(volatile void * const p,
    unsigned int const value, int)
{
    auto const saved = critical_enter();
    auto const q = (unsigned int *)p;
    auto const old = *q;
    *q = old - value;
    critical_exit(saved);
    return old;
}

unsigned int __atomic_fetch_and_4(volatile void * const p,
    unsigned int const value, int)
{
    auto const saved = critical_enter();
    auto const q = (unsigned int *)p;
    auto const old = *q;
    *q = old & value;
    critical_exit(saved);
    return old;
}

unsigned int __atomic_fetch_or_4(volatile void * const p,
    unsigned int const value, int)
{
    auto const saved = critical_enter();
    auto const q = (unsigned int *)p;
    auto const old = *q;
    *q = old | value;
    critical_exit(saved);
    return old;
}

unsigned int __atomic_fetch_xor_4(volatile void * const p,
    unsigned int const value, int)
{
    auto const saved = critical_enter();
    auto const q = (unsigned int *)p;
    auto const old = *q;
    *q = old ^ value;
    critical_exit(saved);
    return old;
}

unsigned int __atomic_exchange_4(volatile void * const p,
    unsigned int const value, int)
{
    auto const saved = critical_enter();
    auto const q = (unsigned int *)p;
    auto const old = *q;
    *q = value;
    critical_exit(saved);
    return old;
}

/*
 * 5-arg form (matches the emitted call convention; see header comment).
 * If *expected == *ptr, store `desired` to *ptr and return true.
 * Otherwise store the current *ptr to *expected and return false.
 */
_Bool __atomic_compare_exchange_4(void volatile * const ptr, void * const expected,
                                 unsigned int const desired,int, int)
{
    auto const saved = critical_enter();
    auto const q = (unsigned int *)ptr;
    auto const old = *q;
    auto const ok = old == *(unsigned int *)expected;
    if (ok) { *q = desired; }
    else { *(unsigned int *)expected = old; }
    critical_exit(saved);
    return ok;
}

unsigned int __atomic_load_4(void volatile const * const p, int)
{
    auto const saved = critical_enter();
    auto const old = *(const unsigned int *)p;
    critical_exit(saved);
    return old;
}

void __atomic_store_4(volatile void * const p, unsigned int const value, int)
{
    auto const saved = critical_enter();
    *(unsigned int *)p = value;
    critical_exit(saved);
}

#endif /* __ARM_ARCH_6M__ */
