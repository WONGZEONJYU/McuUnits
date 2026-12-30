# ============================================================================
# DetectAtomicSupport.cmake
#
# 检测目标架构是否具备硬件原子 RMW 指令（LDREX/STREX 及其后继）。
#
# 提供函数:
#   mcu_units_detect_atomic_support()
#
# 行为:
#   通过 check_cxx_source_compiles() 探针检测 __ARM_ARCH_6M__ 宏（armv6-M 架构）。
#   只有 armv6-M（Cortex-M0 / M0+）没有 LDREX/STREX 等原子 RMW 指令，
#   libstdc++ 的 atomic 在这些架构上无法生成原子指令，需要 lib/xatomic/src/
#   atomic_builtins.c 的回退实现（基于 PRIMASK 临界区）。
#   其余架构（Cortex-M3 / M4 / M7 / M23 / M33 / M55 / M85 等 armv7-M 及以后）
#   均自带硬件原子指令，不需要回退文件。
#   非 ARM 目标（如宿主 x86/x64）同样不需要该回退实现。
#
# 输出（设置在调用者作用域，即本库根 CMakeLists.txt）:
#   MCU_UNITS_HAS_HARDWARE_ATOMICS  TRUE / FALSE
#   （FALSE 表示目标架构没有硬件原子 RMW 指令，应编译回退实现）
# ============================================================================

include_guard()
include(CheckCXXSourceCompiles)

function(mcu_units_detect_atomic_support)
    if(DEFINED MCU_UNITS_HAS_HARDWARE_ATOMICS)
        return()
    endif()

    # 探针：armv6-M（Cortex-M0 / M0+）没有原子 RMW 指令，编译失败 → 无硬件原子
    check_cxx_source_compiles("
        #if defined(__ARM_ARCH_6M__)
        #error McuUnits: target architecture has no hardware atomic RMW instructions
        #endif
        int main() { return 0; }
    " _MCU_UNITS_HAS_HW_ATOMICS
        FAIL_REGEX "McuUnits: target architecture has no hardware atomic RMW instructions"
    )

    if(_MCU_UNITS_HAS_HW_ATOMICS)
        set(MCU_UNITS_HAS_HARDWARE_ATOMICS "TRUE" PARENT_SCOPE)
        message(STATUS "McuUnits: 目标架构具备硬件原子 RMW 指令，不需要原子操作回退实现")
    else()
        set(MCU_UNITS_HAS_HARDWARE_ATOMICS "FALSE" PARENT_SCOPE)
        message(STATUS "McuUnits: 目标架构没有硬件原子 RMW 指令（armv6-M / Cortex-M0 / M0+），将编译原子操作回退实现 (atomic_builtins.c)")
    endif()
endfunction()
