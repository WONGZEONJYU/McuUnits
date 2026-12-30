# XAtomic —— 原子操作模块
#
# 公开头文件在 inc/（xatomic.hpp / xatomic_cxx11.hpp / xbasicatomic.h / xgenericatomic.hpp）。
# 源文件在 src/。
#
# 硬件原子回退实现（atomic_builtins.c）：
#   - 仅 armv6-M（Cortex-M0 / M0+）没有 LDREX/STREX 等硬件原子 RMW 指令，
#     libstdc++ 的 atomic 需要它的回退实现（PRIMASK 临界区）；
#   - 其余架构（M3 / M4 / M7 / M23 / M33 / M55 / M85 等）由编译器/libstdc++
#     自带硬件实现，该文件不参与编译（见 cmake/DetectAtomicSupport.cmake）。
McuUnitsAddModule(
    NAME XAtomic
    INCLUDES_PATH ${CMAKE_CURRENT_SOURCE_DIR}/inc
    SOURCES_PATH ${CMAKE_CURRENT_SOURCE_DIR}/src
    LINK_LIB XGlobal
    OPTIONAL_SOURCES atomic_builtins.c
    OPTIONAL_SOURCES_CONDITION "NOT ${MCU_UNITS_HAS_HARDWARE_ATOMICS}"
)
