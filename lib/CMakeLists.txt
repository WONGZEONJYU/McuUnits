# ============================================================================
# lib/CMakeLists.txt —— 全部模块注册
#
# 每个子目录是一个独立模块（lib/<name>/CMakeLists.txt 由 McuUnitsAddModule() 创建）。
# 顺序无硬性约束（CMake 会自动处理依赖），但按依赖从底层到上层排列，便于阅读。
# 新增模块时：
#   1. 在 lib/<name>/ 下创建模块目录（inc/、src/、CMakeLists.txt）
#   2. 在本文件中添加 add_subdirectory(<name>)
#   3. 在根 CMakeLists.txt 的 Units 伞形目标中登记该模块
# ============================================================================

add_subdirectory(xglobal)
add_subdirectory(tools)
add_subdirectory(xtuplehelper)
add_subdirectory(xatomic)
add_subdirectory(xmath)
add_subdirectory(xcoroutine)
add_subdirectory(wobject)
add_subdirectory(char_dev)
add_subdirectory(memory)
add_subdirectory(xcontainer)
add_subdirectory(designpattern)
add_subdirectory(io)
add_subdirectory(bus)
add_subdirectory(button)
add_subdirectory(xcallable)
add_subdirectory(oshelper)
add_subdirectory(taskbase)
