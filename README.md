# McuUnits

> 面向 STM32 / FreeRTOS 嵌入式开发的模块化 C++ 库。

## 简介

McuUnits 把常用的嵌入式 C++ 基础设施拆分成一组**相互独立、按需链接**的模块（内存管理、容器、并发/任务、协程、对象系统、设计模式、外设抽象等）。每个模块由一个独立的 CMake 目标表示，依赖通过 CMake 的 `PUBLIC` / `INTERFACE` 链接关系自动传播。

- 📖 **使用说明书**：[`docs/USAGE.md`](docs/USAGE.md) —— 如何在你的工程中使用该库、如何按需链接模块、FreeRTOS 自动检测等
- 🛠️ **添加模块指南**：[`docs/ADD_MODULE.md`](docs/ADD_MODULE.md) —— 如何新增一个模块（目录布局、CMake 模板、注册步骤、验证方法、常见陷阱）

## 核心特性

- **按需链接**：只链接你用到的模块，其余依赖自动处理（`EXCLUDE_FROM_ALL` + `PUBLIC` 链接传播）
- **FreeRTOS 自动检测**：AUTO / OFF，自动启用 `USE_FREERTOS` 宏并传播包含目录
- **伞形目标**：`Units` 目标兼容旧工程（链接全部模块），可通过 `-DMcuUnits_ENABLE_UMBRELLA=OFF` 关闭
- **可重复使用的 CMake**：`McuUnitsAddModule()` 工厂函数 + 17 个已有模块的示例，方便新增模块

## 快速开始

```cmake
set(McuUnitsPATH "$ENV{HOME}/Library/McuUnits")
add_subdirectory(${McuUnitsPATH} ${CMAKE_BINARY_DIR}/McuUnits)

# 按需链接（推荐）
target_link_libraries(${CMAKE_PROJECT_NAME} PRIVATE XContainer XMemory)

# 或链接伞形目标（向后兼容）
# target_link_libraries(${CMAKE_PROJECT_NAME} PRIVATE Units)
```

完整说明请见 [`docs/USAGE.md`](docs/USAGE.md)。

## 库结构

```
McuUnits/
├── CMakeLists.txt          # 顶层入口（守卫式 project、FreeRTOS 检测、伞形目标）
├── cmake/
│   ├── DetectFreertos.cmake   # FreeRTOS 自动检测
│   └── CreateModule.cmake     # McuUnitsAddModule() 工厂函数
├── lib/                       # 全部模块（lib/<name>/ 一个目录一个模块）
│   ├── xglobal/  tools/  xatomic/  xmath/  ...
│   └── CMakeLists.txt         # add_subdirectory 注册列表
├── docs/
│   ├── USAGE.md               # 使用说明书
│   └── ADD_MODULE.md          # 添加模块指南
└── README.md                  # 本文件
```

## 系统要求

- CMake 3.22+
- C++20 及以上
- 宿主工程：STM32CubeMX 生成的工程（推荐）或任何基于 CMake 的 C++ 工程

## 许可

见库根目录。
