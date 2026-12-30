# ============================================================================
# CreateModule.cmake
#
# McuUnits 模块工厂函数。
#
# 提供函数:
#   McuUnitsAddModule(
#       NAME <目标名>                    # 必需
#       INCLUDES_PATH <头文件目录>       # 必需（可多个，相对或绝对路径）
#       [SOURCES_PATH <源文件目录>]      # 可选；提供则为静态库，否则为 INTERFACE 库
#       [LINK_LIB <目标>...]             # 可选；公共依赖（PUBLIC 传播，模块间依赖自动处理）
#       [PRIVATE_INCLUDE_PATHS <目录>...] # 可选；私有头文件目录（不传播给使用者；仅静态库支持）
#       [FREERTOS ON|OFF]                # 可选；默认 OFF；ON 时自动链接 FreeRTOS 支持库并启用宏
#       [OPTIONAL_SOURCES <文件>...]      # 可选；按条件才编译的源文件（相对 SOURCES_PATH）
#       [OPTIONAL_SOURCES_CONDITION <条件>] # 可选；可选源文件的 CMake 条件字符串
#                                          # （在本函数上下文中求值；为空表示恒包含，
#                                          #  例如 "NOT MCU_UNITS_HAS_HARDWARE_ATOMICS"）
#   )
#
# 行为:
#   - 静态库：递归收集 SOURCES_PATH 下的 *.c / *.cpp 源文件、源目录下的内部头文件
#     （如 wobject_p.hpp / xabstractthread_p.hpp），以及 INCLUDES_PATH 下的公开头文件。
#     源目录以 PRIVATE 包含目录暴露（供源文件内部相对 include 使用）。
#   - INTERFACE 库：仅收集 INCLUDES_PATH 下的公开头文件，供 IDE 与消费者使用。
#   - 公开头文件以 $<BUILD_INTERFACE:...> 的 PUBLIC/INTERFACE 方式暴露，
#     消费者可通过 <xxx.hpp> 引用。
#   - LINK_LIB 以 PUBLIC/INTERFACE 链接（传播给消费者），实现模块间依赖的自动处理。
#   - FREERTOS ON 且检测到 FreeRTOS 时，链接内部的 McuUnitsFreertosSupport（PUBLIC）。
#   - 所有模块统一声明 C++20 编译特性（PUBLIC 传播）。
#
# 源文件使用 CONFIGURE_DEPENDS：新增/删除文件会触发自动重新配置，无需手动重新 cmake。
# ============================================================================

include_guard()

function(McuUnitsAddModule)
    set(oneValueArgs NAME SOURCES_PATH INCLUDES_PATH FREERTOS OPTIONAL_SOURCES_CONDITION)
    set(multiValueArgs LINK_LIB PRIVATE_INCLUDE_PATHS OPTIONAL_SOURCES)

    cmake_parse_arguments(MOD
        ""
        "${oneValueArgs}"
        "${multiValueArgs}"
        ${ARGN}
    )

    # ---- 参数校验 ----
    if(NOT MOD_NAME)
        message(FATAL_ERROR "McuUnitsAddModule: 缺少必需参数 NAME")
    endif()
    if(NOT MOD_INCLUDES_PATH)
        message(FATAL_ERROR "McuUnitsAddModule(${MOD_NAME}): 缺少必需参数 INCLUDES_PATH")
    endif()
    if(MOD_FREERTOS AND NOT MOD_FREERTOS STREQUAL "ON" AND NOT MOD_FREERTOS STREQUAL "OFF")
        message(FATAL_ERROR "McuUnitsAddModule(${MOD_NAME}): FREERTOS 参数必须为 ON 或 OFF")
    endif()
    if(NOT MOD_SOURCES_PATH AND MOD_PRIVATE_INCLUDE_PATHS)
        message(FATAL_ERROR "McuUnitsAddModule(${MOD_NAME}): INTERFACE 库不支持 PRIVATE_INCLUDE_PATHS（无法表达私有包含目录）")
    endif()

    # 根据库类型选择链接/包含关键字
    if(MOD_SOURCES_PATH)
        set(_MOD_PROP "PUBLIC")
    else()
        set(_MOD_PROP "INTERFACE")
    endif()

    # ---- 收集公开头文件 ----
    file(GLOB_RECURSE MOD_PUBLIC_HEADERS
        CONFIGURE_DEPENDS
        "${MOD_INCLUDES_PATH}/*.h"
        "${MOD_INCLUDES_PATH}/*.hpp"
    )
    if(NOT MOD_PUBLIC_HEADERS)
        message(FATAL_ERROR "McuUnitsAddModule(${MOD_NAME}): 在 ${MOD_INCLUDES_PATH} 下未找到任何公开头文件 (*.h/*.hpp)")
    endif()

    # ---- 创建目标 ----
    if(MOD_SOURCES_PATH)
        file(GLOB_RECURSE MOD_SOURCES
            CONFIGURE_DEPENDS
            "${MOD_SOURCES_PATH}/*.c"
            "${MOD_SOURCES_PATH}/*.cpp"
            "${MOD_SOURCES_PATH}/*.cc"
            "${MOD_SOURCES_PATH}/*.cxx"
        )
        file(GLOB_RECURSE MOD_INTERNAL_HEADERS
            CONFIGURE_DEPENDS
            "${MOD_SOURCES_PATH}/*.h"
            "${MOD_SOURCES_PATH}/*.hpp"
        )

        # ---- 可选条件编译源文件（例如某个架构下才需要的文件） ----
        # 先从 glob 结果中移除这些文件，再按条件重新加入；
        # 条件为空表示恒包含。条件字符串在本函数上下文中直接求值。
        foreach(_optional_src IN LISTS MOD_OPTIONAL_SOURCES)
            get_filename_component(_optional_abs "${MOD_SOURCES_PATH}/${_optional_src}" ABSOLUTE)
            # 对路径中非字母数字/下划线/斜杠的字符做正则转义
            string(REGEX REPLACE "([^A-Za-z0-9_/])" "\\\\\\1" _optional_abs_escaped "${_optional_abs}")
            list(FILTER MOD_SOURCES EXCLUDE REGEX "^${_optional_abs_escaped}$")

            # 条件为空表示恒包含；否则在函数上下文中用 cmake_language(EVAL) 求值
            # （直接 if(${条件字符串}) 会把复合条件如 "NOT X" 当作普通字符串，故不可用）
            set(_optional_include TRUE)
            if(MOD_OPTIONAL_SOURCES_CONDITION)
                cmake_language(EVAL CODE "if(${MOD_OPTIONAL_SOURCES_CONDITION})
                    set(_optional_include_result TRUE)
                else()
                    set(_optional_include_result FALSE)
                endif()")
                set(_optional_include "${_optional_include_result}")
            endif()

            if(_optional_include)
                if(NOT EXISTS "${_optional_abs}")
                    message(FATAL_ERROR "McuUnitsAddModule(${MOD_NAME}): 可选源文件不存在: ${_optional_abs}")
                endif()
                list(APPEND MOD_SOURCES "${_optional_abs}")
            endif()
        endforeach()

        if(NOT MOD_SOURCES)
            message(FATAL_ERROR "McuUnitsAddModule(${MOD_NAME}): 在 ${MOD_SOURCES_PATH} 下未找到任何源文件")
        endif()
        add_library(${MOD_NAME} STATIC EXCLUDE_FROM_ALL
            ${MOD_SOURCES}
            ${MOD_INTERNAL_HEADERS}
            ${MOD_PUBLIC_HEADERS}
        )
    else()
        add_library(${MOD_NAME} INTERFACE)
        target_sources(${MOD_NAME} INTERFACE ${MOD_PUBLIC_HEADERS})
    endif()

    # ---- 包含目录 ----
    target_include_directories(${MOD_NAME}
        ${_MOD_PROP}
            $<BUILD_INTERFACE:${MOD_INCLUDES_PATH}>
    )

    if(MOD_SOURCES_PATH)
        # 私有源目录：仅供源文件内部相对 include 使用，不传播给消费者
        target_include_directories(${MOD_NAME}
            PRIVATE
                ${MOD_SOURCES_PATH}
        )
        if(MOD_PRIVATE_INCLUDE_PATHS)
            target_include_directories(${MOD_NAME}
                PRIVATE
                    ${MOD_PRIVATE_INCLUDE_PATHS}
            )
        endif()
    endif()

    # ---- 链接依赖（PUBLIC/INTERFACE 传播，模块间依赖自动处理） ----
    if(MOD_LINK_LIB)
        target_link_libraries(${MOD_NAME} ${_MOD_PROP} ${MOD_LINK_LIB})
    endif()

    # ---- FreeRTOS 支持（仅当检测到 FreeRTOS 时才链接） ----
    if(MOD_FREERTOS STREQUAL "ON" AND MCU_UNITS_USE_FREERTOS)
        target_link_libraries(${MOD_NAME} ${_MOD_PROP} McuUnitsFreertosSupport)
    endif()

    # ---- C++20（PUBLIC/INTERFACE 传播） ----
    target_compile_features(${MOD_NAME} ${_MOD_PROP} cxx_std_20)
endfunction()
