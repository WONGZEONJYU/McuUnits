# ============================================================================
# DetectFreertos.cmake
#
# McuUnits 的 FreeRTOS 自动检测。
#
# 提供函数:
#   mcu_units_detect_freertos()
#
# 行为:
#   读取缓存变量 McuUnits_USE_FREERTOS（可选，AUTO / OFF，默认 AUTO）。
#   AUTO 模式下依次尝试以下三种检测方法（任一命中即启用 FreeRTOS）:
#     1. 工程中存在名为 FreeRTOS 的库目标（例如 STM32CubeMX 生成的 OBJECT 库）
#     2. 父工程目标（${CMAKE_PROJECT_NAME}）的 COMPILE_DEFINITIONS 中包含 USE_FREERTOS
#     3. 从项目根目录（${CMAKE_SOURCE_DIR}）递归查找 FreeRTOS.h
#        （先排除构建输出/版本控制目录；若未找到再回退到整个项目根目录）
#   当 McuUnits_USE_FREERTOS 为 OFF 时强制禁用。
#   注意: ON 已被移除。FreeRTOS 不应被强制定义/启用——
#   用户没有添加 FreeRTOS 时，库不得启用任何 FreeRTOS 相关宏。
#
# 输出（设置在调用者作用域，即本库根 CMakeLists.txt）:
#   MCU_UNITS_USE_FREERTOS          布尔值 TRUE / FALSE
#   MCU_UNITS_FREERTOS_INCLUDE_DIRS 含有 FreeRTOS.h 和 FreeRTOSConfig.h 的目录列表
#                                   （供 McuUnitsFreertosSupport 使用）
# ============================================================================

include_guard()

# ---- 内部辅助函数: 从项目根目录递归查找某个文件 ----
# 参数:
#   _var      输出变量名（绝对路径；未找到时为空）
#   _filename 文件名（如 FreeRTOS.h）
# 行为（两阶段，按优先级）:
#   1. 在项目根目录递归搜索，跳过构建输出与版本控制目录
#      （build/ Build/ cmake-build-*/ out/ .git/），返回匹配到的第一个文件；
#   2. 若第一阶段没有找到，回退到整个项目根目录搜索（例如 FetchContent
#      把依赖拉到了 build/_deps/ 下），仅跳过 .git/。
function(_mcu_units_find_file_recursive _var _filename)
    file(GLOB_RECURSE _mcu_units_find_candidates
        CONFIGURE_DEPENDS
        LIST_DIRECTORIES FALSE
        "${CMAKE_SOURCE_DIR}/${_filename}"
    )
    list(FILTER _mcu_units_find_candidates EXCLUDE REGEX
        "(^|/)(\\.git|build|Build|cmake-build-[^/]+|out)(/|$)"
    )
    if(NOT _mcu_units_find_candidates)
        file(GLOB_RECURSE _mcu_units_find_candidates
            CONFIGURE_DEPENDS
            LIST_DIRECTORIES FALSE
            "${CMAKE_SOURCE_DIR}/${_filename}"
        )
        list(FILTER _mcu_units_find_candidates EXCLUDE REGEX
            "(^|/)\\.git(/|$)"
        )
    endif()
    if(_mcu_units_find_candidates)
        list(GET _mcu_units_find_candidates 0 _mcu_units_find_first)
        set(${_var} "${_mcu_units_find_first}" PARENT_SCOPE)
    else()
        set(${_var} "" PARENT_SCOPE)
    endif()
endfunction()

function(mcu_units_detect_freertos)
    if(NOT DEFINED McuUnits_USE_FREERTOS)
        set(McuUnits_USE_FREERTOS "AUTO")
    endif()

    if(McuUnits_USE_FREERTOS STREQUAL "ON")
        message(FATAL_ERROR
            "McuUnits_USE_FREERTOS=ON 已被移除。\n"
            "请不要强制启用 FreeRTOS：用户没有添加 FreeRTOS 时，库不得定义/启用 USE_FREERTOS。\n"
            "FreeRTOS 会在检测到时自动启用（AUTO 模式，见 cmake/DetectFreertos.cmake）。")
    endif()

    set(_mcu_units_freertos_found FALSE)

    if(McuUnits_USE_FREERTOS STREQUAL "OFF")
        message(STATUS "McuUnits: FreeRTOS 被用户强制关闭 (McuUnits_USE_FREERTOS=OFF)")
    else()
        # ---- 方法 1：工程中存在 FreeRTOS 目标 ----
        if(TARGET FreeRTOS)
            set(_mcu_units_freertos_found TRUE)
            message(STATUS "McuUnits: 检测到 FreeRTOS 目标 (FreeRTOS)，启用 FreeRTOS")
        endif()

        # ---- 方法 2：父工程目标定义了 USE_FREERTOS 宏 ----
        if(NOT _mcu_units_freertos_found AND TARGET "${CMAKE_PROJECT_NAME}")
            get_target_property(_mcu_units_parent_defs "${CMAKE_PROJECT_NAME}" COMPILE_DEFINITIONS)
            if(_mcu_units_parent_defs)
                foreach(_mcu_units_def IN LISTS _mcu_units_parent_defs)
                    if(_mcu_units_def MATCHES "^USE_FREERTOS(=|$)")
                        set(_mcu_units_freertos_found TRUE)
                        message(STATUS "McuUnits: 检测到父工程目标定义了 USE_FREERTOS，启用 FreeRTOS")
                        break()
                    endif()
                endforeach()
            endif()
        endif()

        # ---- 方法 3：从项目根目录递归查找 FreeRTOS.h ----
        if(NOT _mcu_units_freertos_found)
            _mcu_units_find_file_recursive(_mcu_units_freertos_h_path FreeRTOS.h)
            if(_mcu_units_freertos_h_path)
                set(_mcu_units_freertos_found TRUE)
                message(STATUS "McuUnits: 在 ${_mcu_units_freertos_h_path} 找到 FreeRTOS.h，启用 FreeRTOS")
            endif()
        endif()
    endif()

    # ---- 定位 FreeRTOS 相关头文件目录（仅在启用时） ----
    set(_mcu_units_freertos_include_dirs "")
    if(_mcu_units_freertos_found)
        _mcu_units_find_file_recursive(_mcu_units_freertos_h_path FreeRTOS.h)
        if(_mcu_units_freertos_h_path)
            get_filename_component(_mcu_units_freertos_inc_dir "${_mcu_units_freertos_h_path}" DIRECTORY)
            list(APPEND _mcu_units_freertos_include_dirs "${_mcu_units_freertos_inc_dir}")
        endif()

        _mcu_units_find_file_recursive(_mcu_units_config_h_path FreeRTOSConfig.h)
        if(_mcu_units_config_h_path)
            get_filename_component(_mcu_units_config_inc_dir "${_mcu_units_config_h_path}" DIRECTORY)
            list(APPEND _mcu_units_freertos_include_dirs "${_mcu_units_config_inc_dir}")
        endif()

        list(REMOVE_DUPLICATES _mcu_units_freertos_include_dirs)

        if(NOT _mcu_units_freertos_include_dirs)
            message(WARNING "McuUnits: 启用了 FreeRTOS，但未找到 FreeRTOS.h / FreeRTOSConfig.h，请检查工程结构")
        endif()
    endif()

    # 输出给调用者（根 CMakeLists.txt）
    set(MCU_UNITS_USE_FREERTOS "${_mcu_units_freertos_found}" PARENT_SCOPE)
    set(MCU_UNITS_FREERTOS_INCLUDE_DIRS "${_mcu_units_freertos_include_dirs}" PARENT_SCOPE)
endfunction()
