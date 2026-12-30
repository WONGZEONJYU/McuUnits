# ============================================================================
# McuUnits —— 模块化 C++ 库
#
# 本库通过 add_subdirectory() 被消费工程引用（例如 STM32CubeMX 生成的工程）。
# 每个 lib/<name>/ 目录是一个独立模块，由 McuUnitsAddModule() 工厂函数创建。
#
# 主要内容:
#   1. 守卫式 project()（仅当本库被直接作为根工程构建时定义）
#   2. FreeRTOS 自动检测（AUTO / OFF，见 cmake/DetectFreertos.cmake）
#   3. 硬件原子操作指令检测（armv6-M / Cortex-M0 / M0+ 无 LDREX/STREX，
#      见 cmake/DetectAtomicSupport.cmake）
#   4. 内部 FreeRTOS 支持接口库 McuUnitsFreertosSupport（传播 USE_FREERTOS 宏与头文件路径）
#   5. add_subdirectory(lib) —— 构建全部模块
#   6. 伞形目标 Units（可通过 McuUnits_ENABLE_UMBRELLA=OFF 关闭）
# ============================================================================

cmake_minimum_required(VERSION 3.22)

# 守卫式 project()：被 add_subdirectory() 消费时不重复定义
if(CMAKE_SOURCE_DIR STREQUAL CMAKE_CURRENT_SOURCE_DIR)
    project(McuUnits VERSION 1.0.0 LANGUAGES C CXX)
endif()

# 伞形目标选项
option(McuUnits_ENABLE_UMBRELLA "Build the Units umbrella target (links all modules)" ON)

# ---- FreeRTOS 自动检测 ----
include(cmake/DetectFreertos.cmake)
mcu_units_detect_freertos()

# ---- 硬件原子操作指令检测（armv6-M 无 LDREX/STREX，需编译回退实现） ----
include(cmake/DetectAtomicSupport.cmake)
mcu_units_detect_atomic_support()

# ---- FreeRTOS 支持接口库（仅在检测到 FreeRTOS 时创建） ----
# 它承载以下职责:
#   - 定义 USE_FREERTOS 编译宏（PUBLIC，传播给链接它的所有模块）
#   - 链接 stm32cubemx（如果宿主工程存在该目标），以传播 HAL / FreeRTOS 包含目录
#   - 直接添加检测到的 FreeRTOS / FreeRTOSConfig.h 所在目录（回退路径）
if(MCU_UNITS_USE_FREERTOS)
    add_library(McuUnitsFreertosSupport INTERFACE)
    target_compile_definitions(McuUnitsFreertosSupport INTERFACE USE_FREERTOS)
    if(TARGET stm32cubemx)
        target_link_libraries(McuUnitsFreertosSupport INTERFACE stm32cubemx)
    endif()
    if(MCU_UNITS_FREERTOS_INCLUDE_DIRS)
        target_include_directories(McuUnitsFreertosSupport INTERFACE ${MCU_UNITS_FREERTOS_INCLUDE_DIRS})
    endif()
endif()

# ---- 构建全部模块 ----
include(cmake/CreateModule.cmake)
add_subdirectory(lib)

# ---- 伞形目标 Units ----
# 默认链接全部模块；保留以兼容旧的消费方式（target_link_libraries(... Units)）。
# 消费者也可以按需链接单个模块（如 XGlobal / XMemory / OsHelper），依赖自动处理。
if(McuUnits_ENABLE_UMBRELLA)
    add_library(Units INTERFACE)
    target_link_libraries(Units INTERFACE
        XGlobal XTools XTupleHelper XAtomic XMath XCoroutine
        WObject CHAR_DEV XMemory XContainer XDesignPattern
        IO XBus XButton XCallable OsHelper TaskBase
    )
    if(MCU_UNITS_USE_FREERTOS)
        target_compile_definitions(Units INTERFACE USE_FREERTOS)
    endif()
endif()
