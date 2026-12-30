# 添加模块指南（How to Add a New Module）

> 本指南面向希望在 McuUnits 库中新增模块的开发者。
> 它描述了完整的添加流程、目录约定、CMake 模板、FreeRTOS 支持方式、验证步骤与常见陷阱。
> 读完本指南，你应该能把一个新模块正确地接入到库中，并让它被自动按需链接。

---

## 1. 总体流程（5 步 Checklist）

在 `lib/` 下添加一个新模块，需要完成以下 5 步：

1. **创建模块目录**：在 `lib/<name>/` 下创建 `inc/`（公开头文件）与 `src/`（源文件，INTERFACE 库可不创建）
2. **编写模块 CMakeLists.txt**：在 `lib/<name>/CMakeLists.txt` 中调用 `McuUnitsAddModule()` 工厂函数
3. **注册到 lib/CMakeLists.txt**：在 `lib/CMakeLists.txt` 中添加 `add_subdirectory(<name>)`
4. **登记到伞形目标 Units**：在根 `CMakeLists.txt` 的 `Units` 目标中登记该模块目标名
5. **构建验证**：在宿主工程中重新配置并构建，确认新模块被正确识别且按需链接生效

> 注意：以下所有路径均相对于库根目录 `~/Library/McuUnits/`（或你实际的库路径）。

---

## 2. 目录布局与命名约定

### 2.1 标准布局

```
lib/<name>/
├── CMakeLists.txt        # 模块构建脚本（由 McuUnitsAddModule() 生成目标）
├── inc/                  # 公开头文件目录（必须；以 <xxx.hpp> 角括号引用）
│   └── xxx.hpp
└── src/                  # 源文件目录（静态库必须；INTERFACE 库可省略）
    ├── xxx.cpp
    └── xxx_p.hpp         # 内部头文件（仅源文件内部使用，不传播给消费者）
```

- **INTERFACE 库**（仅头文件/模板）：不需要 `src/`，`SOURCES_PATH` 省略，只有 `inc/`。
- **静态库**（含 `.cpp`）：必须有 `src/`，`SOURCES_PATH` 指向 `src/`。

### 2.2 命名约定

| 项目 | 约定 | 示例 |
|------|------|------|
| 模块目录名 | 小写 + 下划线 | `xfoo` |
| 目标名（CMake 目标） | 大驼峰，全库唯一 | `XFoo` |
| 公开头文件 | `<module>.hpp`，小写 + 下划线 | `xfoo.hpp` |
| 源文件 | 小写 + 下划线 | `xfoo.cpp` |
| 内部头文件 | `<xxx>_p.hpp`（以 `_p` 结尾，`_p` = private） | `xfoo_p.hpp` |

命名要点：

- **目标名必须全库唯一**。同名目标会导致 CMake 配置错误。
- **公开头文件**通过 `#include <xfoo.hpp>` 角括号方式被消费者引用，文件放在 `inc/` 下。
- **内部头文件**放在 `src/` 下，通过源文件的相对包含（`"xfoo_p.hpp"`）引用，**不**放在 `inc/` 下，否则会被误导出为公开头文件。
- 源文件内部需要包含的公共头文件使用角括号 `#include <xfoo.hpp>`；包含内部头文件使用双引号相对路径 `#include "xfoo_p.hpp"`。

---

## 3. CMakeLists.txt 模板

每个模块只需要一个 `CMakeLists.txt`，由 `McuUnitsAddModule()` 工厂函数生成对应的 CMake 目标。

### 3.1 INTERFACE 库模板（仅头文件/模板，无源文件）

适用于纯模板/内联头文件的模块（如 `XMemory`、`XDesignPattern`）。

```cmake
McuUnitsAddModule(
    NAME XFoo
    INCLUDES_PATH ${CMAKE_CURRENT_SOURCE_DIR}/inc
    LINK_LIB XGlobal XTools        # 可选：公共依赖（PUBLIC 传播）
    FREERTOS OFF                   # 可选：是否链接 FreeRTOS 支持库（默认 OFF）
)
```

### 3.2 静态库模板（含源文件）

适用于含 `.cpp` 实现的模块（如 `XGlobal`、`XContainer`）。

```cmake
McuUnitsAddModule(
    NAME XFoo
    INCLUDES_PATH ${CMAKE_CURRENT_SOURCE_DIR}/inc
    SOURCES_PATH ${CMAKE_CURRENT_SOURCE_DIR}/src
    LINK_LIB XGlobal XTools
    FREERTOS OFF
)
```

### 3.3 参数说明

| 参数 | 必需 | 说明 |
|------|------|------|
| `NAME` | 是 | 目标名（大驼峰），全库唯一。决定 CMake 目标名，例如 `XFoo`。 |
| `INCLUDES_PATH` | 是 | 公开头文件目录（`${CMAKE_CURRENT_SOURCE_DIR}/inc`）。 |
| `SOURCES_PATH` | 否 | 源文件目录（`${CMAKE_CURRENT_SOURCE_DIR}/src`）。**省略时生成 INTERFACE 库**；**必须与 `SOURCES_PATH` 一起传递**时才生成静态库。 |
| `LINK_LIB` | 否 | 模块的公共依赖目标名列表（如 `XGlobal XTools`）。以 PUBLIC/INTERFACE 方式传播给链接本模块的所有消费者，模块间依赖自动处理。 |
| `PRIVATE_INCLUDE_PATHS` | 否 | 私有头文件目录列表（**仅静态库支持**；INTERFACE 库直接报 FATAL_ERROR）。用于存放不希望被源文件相对路径之外引用的私有头文件。 |
| `FREERTOS` | 否 | `ON` 或 `OFF`，默认 `OFF`。`ON` 且检测到 FreeRTOS 时，自动链接内部的 `McuUnitsFreertosSupport`（传播 `USE_FREERTOS` 宏与 FreeRTOS 包含目录）。 |
| `OPTIONAL_SOURCES` | 否 | 可选源文件列表（相对 `SOURCES_PATH` 的文件名，例如 `atomic_builtins.c`）。仅在 `OPTIONAL_SOURCES_CONDITION` 为真时才加入静态库源文件；文件仍必须存在于源目录下。 |
| `OPTIONAL_SOURCES_CONDITION` | 否 | 可选源文件的 CMake 条件字符串（在本函数上下文中求值，例如 `"NOT MCU_UNITS_HAS_HARDWARE_ATOMICS"`）。省略时视为恒包含。 |

### 3.4 按条件编译的可选源文件（OPTIONAL_SOURCES）

某些模块可能需要“仅在特定目标架构下才编译的源文件”（例如 `XAtomic` 的硬件原子回退实现 `atomic_builtins.c`，仅 armv6-M / Cortex-M0 / M0+ 才编译，其余架构由编译器/libstdc++ 提供硬件实现）。

做法：

1. 在 `McuUnitsAddModule()` 中声明 `OPTIONAL_SOURCES`（相对 `SOURCES_PATH` 的文件名）与 `OPTIONAL_SOURCES_CONDITION`（CMake 条件字符串）；
2. 可选文件**仍需**放在 `SOURCES_PATH` 下（工厂函数会先按 glob 收集，再按条件移除/重新加入）；
3. 条件字符串在工厂函数上下文中用 `cmake_language(EVAL)` 求值，支持 `NOT` 与复合条件，例如 `"NOT MCU_UNITS_HAS_HARDWARE_ATOMICS"`；
4. 若条件为假，该文件不会进入 `add_library` 的源文件列表（不编译、不链接）；文件本身仍应通过宏（如 `__ARM_ARCH_6M__`）做一层隔离，作为双重保护。

示例（`lib/xatomic/CMakeLists.txt`）：

```cmake
McuUnitsAddModule(
    NAME XAtomic
    INCLUDES_PATH ${CMAKE_CURRENT_SOURCE_DIR}/inc
    SOURCES_PATH ${CMAKE_CURRENT_SOURCE_DIR}/src
    LINK_LIB XGlobal
    OPTIONAL_SOURCES atomic_builtins.c
    OPTIONAL_SOURCES_CONDITION "NOT ${MCU_UNITS_HAS_HARDWARE_ATOMICS}"
)
```

> 注意：`OPTIONAL_SOURCES` 的条件为空时表示恒包含（等价于普通源文件）。条件不为空时，条件为假的情况下文件会被移除，但仍必须存在（否则报 FATAL_ERROR），以便未来条件翻转时不需要改路径。

> 提示：
> - `SOURCES_PATH` 的有无决定库类型：有 `SOURCES_PATH` → 静态库；无 → INTERFACE 库。
> - `LINK_LIB` 中的目标名必须是库内已注册的目标名（如 `XGlobal`、`XTools`、`XMemory`），区分大小写。
> - `FREERTOS ON` **不会**自动链接 FreeRTOS 本身（OBJECT 库）；它只链接 `McuUnitsFreertosSupport`（定义 `USE_FREERTOS` 宏 + 传播 FreeRTOS 包含目录）。FreeRTOS 的 OBJECT 目标由宿主工程自行链接。

---

## 4. 注册模块

### 4.1 注册到 lib/CMakeLists.txt

编辑 `lib/CMakeLists.txt`，在合适位置（按依赖从底层到上层排列）添加一行：

```cmake
add_subdirectory(xfoo)
```

`<name>` 与目录名一致（如 `xfoo`）。

> 顺序没有硬性约束（CMake 自动处理依赖），但按依赖从底层到上层排列便于阅读和排查问题。

### 4.2 登记到伞形目标 Units

编辑根 `CMakeLists.txt`，在伞形目标 `Units` 的 `target_link_libraries(Units INTERFACE ...)` 列表中登记该模块目标名：

```cmake
target_link_libraries(Units INTERFACE
    XGlobal XTools XTupleHelper XAtomic XMath XCoroutine
    WObject CHAR_DEV XMemory XContainer XDesignPattern
    IO XBus XButton XCallable OsHelper TaskBase
    XFoo                                 # ← 新增
)
```

如果希望伞形目标保持为“全部模块”，每次新增模块都要登记；否则 `Units` 只链接列表中登记的模块。

---

## 5. FreeRTOS 支持说明

### 5.1 什么情况下使用 FREERTOS ON

如果你的模块需要：

- 使用 FreeRTOS 类型（`TaskHandle_t`、`QueueHandle_t`、`SemaphoreHandle_t`、`EventGroupHandle_t`、`XQueue`、`TickType_t` 等）；
- 包含 `FreeRTOS.h`、`task.h`、`queue.h`、`semphr.h` 等 FreeRTOS 头文件；

请设置 `FREERTOS ON`。

### 5.2 它做了什么

当 `FREERTOS ON` 且库的 FreeRTOS 自动检测（`cmake/DetectFreertos.cmake`）判定为启用时：

- 该模块会链接 `McuUnitsFreertosSupport`（PUBLIC/INTERFACE）；
- 消费者在使用该模块时会自动获得：
  - `USE_FREERTOS` 编译宏（`target_compile_definitions`，PUBLIC 传播）；
  - 检测到的 FreeRTOS / FreeRTOSConfig.h 所在目录（包含路径）。

### 5.3 它不做什么

- 不会自动链接 FreeRTOS 的 OBJECT 库（`FreeRTOS`）；OBJECT 库不能被静态库/INTERFACE 库直接链接。
- FreeRTOS 的源文件由**宿主工程**自行编译和链接（例如 STM32CubeMX 工程会生成 `FreeRTOS` OBJECT 库并链接到最终目标）。
- 如果检测到 FreeRTOS，`USE_FREERTOS` 宏会通过 `McuUnitsFreertosSupport` 传播给所有链接了该支持库的模块；如果 FreeRTOS 被关闭（`-DMcuUnits_USE_FREERTOS=OFF`），`FREERTOS ON` 被静默忽略（不会链接支持库，宏也不会被定义）。

### 5.4 检测方式

FreeRTOS 自动检测由 `cmake/DetectFreertos.cmake` 提供，默认 AUTO：

- **方法 1**：工程中存在名为 `FreeRTOS` 的库目标（如 CubeMX 生成的 OBJECT 库）；
- **方法 2**：父工程目标 `${CMAKE_PROJECT_NAME}` 的 `COMPILE_DEFINITIONS` 中包含 `USE_FREERTOS`；
- **方法 3**：从项目根目录（`${CMAKE_SOURCE_DIR}`）递归查找 `FreeRTOS.h`（先排除 `build/`、`.git/` 等目录；若第一阶段未找到再回退到整个项目根目录）。

也可以通过 `-DMcuUnits_USE_FREERTOS=OFF` 强制禁用（见 `docs/USAGE.md` 第 6 节）。注意不支持 `ON`——FreeRTOS 不应被强制定义/启用。

---

## 6. 构建验证

### 6.1 宿主工程构建

在消费工程（例如 `g071g8u6`）中重新配置并构建：

```bash
cmake --preset Debug
cmake --build
```

或使用 build-cmake skill 的脚本（见 `~/.codex/skills/stm32-hal-development/skills/build-cmake/`）。

### 6.2 按需链接验证（临时测试工程）

验证新模块按需链接真正生效（未被引用的模块不会被构建）：

```bash
mkdir -p /tmp/mytest && cd /tmp/mytest
# 写入最小 CMakeLists.txt，add_subdirectory(${McuUnitsPATH} ...)
# 只链接新模块，例如 XFoo
cmake -S . -B build -G Ninja
cmake --build build
```

观察输出：

- 只构建了新模块及其依赖（如 `[1/5] XFoo`、`[2/5] XGlobal` 等）；
- 未被引用的其他模块（如 `OsHelper`）不会出现。

### 6.3 配置输出检查

配置时观察输出日志，确认：

```
McuUnits: 检测到 FreeRTOS 目标 (FreeRTOS)，启用 FreeRTOS
```

（如果宿主工程确实启用了 FreeRTOS）。

---

## 7. 常见陷阱

| 陷阱 | 现象 | 解决办法 |
|------|------|----------|
| **缺依赖声明** | 编译报错找不到 `<xglobal.hpp>` 等头文件 | 在 `LINK_LIB` 中补上对应模块目标名，例如 `LINK_LIB XGlobal XTools` |
| **INTERFACE 库误用 SOURCES_PATH** | 配置失败或产生空静态库 | INTERFACE 库不传 `SOURCES_PATH`；如需源文件请改为静态库 |
| **PRIVATE_INCLUDE_PATHS 误用** | INTERFACE 库报 `PRIVATE_INCLUDE_PATHS ... 不支持` | INTERFACE 库直接报 FATAL_ERROR；私有头文件放在 `src/` 下并通过相对包含引用 |
| **头文件暴露内部头** | 消费者引用了 `_p.hpp` 或内部实现 | 内部头文件放在 `src/` 下（`_p.hpp` 命名），公开头文件放在 `inc/` 下 |
| **忘记 FREERTOS ON** | 编译时找不到 `FreeRTOS.h` / `TaskHandle_t` | 在 `McuUnitsAddModule` 中加 `FREERTOS ON` |
| **include 路径写错** | 模块无法被找到 | `INCLUDES_PATH` / `SOURCES_PATH` 必须写 `${CMAKE_CURRENT_SOURCE_DIR}/...`，不能写相对路径 |
| **LINK_LIB 目标名拼写错误** | 配置错误：`目标不存在` | 目标名区分大小写，例如 `XGlobal` 不是 `XGlobal` |
| **新增文件后不重新配置** | 新文件无法被编译 | `McuUnitsAddModule` 使用 `CONFIGURE_DEPENDS` 自动重新配置；若不生效，执行 `cmake --build --target rebuild_cache` 或删除 build 目录重配 |
| **伞形目标未登记** | 伞形目标构建失败 | 在根 `CMakeLists.txt` 的 `Units` 链接列表中登记 |
| **目标名与目录名不一致** | 难以维护 | 目录小写（`xfoo`），目标名大驼峰（`XFoo`），但两者都要在所有地方一致 |

---

## 8. 提交前检查清单

- [ ] `inc/` 目录下至少有一个公开头文件（`*.hpp` / `*.h`）
- [ ] 静态库 `src/` 目录下至少有一个源文件（`*.cpp` / `*.c`）
- [ ] `NAME` 全库唯一
- [ ] `LINK_LIB` 列出所有直接依赖（区分大小写）
- [ ] `FREERTOS ON` 已按需设置（引用 FreeRTOS 类型/头文件时）
- [ ] 在 `lib/CMakeLists.txt` 中已注册 `add_subdirectory(<name>)`
- [ ] 在根 `CMakeLists.txt` 的伞形目标 `Units` 中已登记
- [ ] 宿主工程 `cmake --preset Debug && cmake --build` 成功
- [ ] 按需链接测试通过（临时测试工程只链接新模块，未构建其他模块）

---

## 9. 完整示例：添加 `xfoo` 模块

### 9.1 目录结构

```
lib/xfoo/
├── CMakeLists.txt
├── inc/
│   └── xfoo.hpp
└── src/
    ├── xfoo.cpp
    └── xfoo_p.hpp
```

### 9.2 公开头文件 `inc/xfoo.hpp`

```cpp
#pragma once

namespace XFoo {

class XFooImpl;  // 前置声明

class XFoo {
public:
    XFoo();
    ~XFoo();
    void doSomething();
private:
    struct Impl;
    Impl* m_impl;
};

}  // namespace XFoo
```

### 9.3 源文件 `src/xfoo.cpp`

```cpp
#include <xfoo.hpp>        // 公开头文件：角括号
#include "xfoo_p.hpp"     // 内部头文件：双引号相对路径

namespace XFoo {

XFoo::XFoo() { }
XFoo::~XFoo() { }
void XFoo::doSomething() { }

}  // namespace XFoo
```

### 9.4 内部头文件 `src/xfoo_p.hpp`

```cpp
#pragma once

namespace XFoo {

struct XFooImpl;

}  // namespace XFoo
```

### 9.5 模块 CMakeLists.txt

```cmake
McuUnitsAddModule(
    NAME XFoo
    INCLUDES_PATH ${CMAKE_CURRENT_SOURCE_DIR}/inc
    SOURCES_PATH ${CMAKE_CURRENT_SOURCE_DIR}/src
    LINK_LIB XGlobal
    FREERTOS OFF
)
```

### 9.6 注册

`lib/CMakeLists.txt`：

```cmake
add_subdirectory(xfoo)
```

根 `CMakeLists.txt` 的伞形目标：

```cmake
target_link_libraries(Units INTERFACE
    ...
    XFoo
)
```

### 9.7 验证

```bash
# 在消费工程中
cmake --preset Debug && cmake --build
```

预期结果：

- 配置成功（输出中看到 `McuUnits: ...` 日志）
- 构建成功，`xfoo.o` 被编译
- 伞形目标 `Units` 包含 `XFoo`

---

## 10. 相关文件速查表

| 文件 | 作用 |
|------|------|
| 库根 `CMakeLists.txt` | 顶层构建入口：守卫式 project()、FreeRTOS 检测、伞形目标 |
| `cmake/DetectFreertos.cmake` | FreeRTOS 自动检测（AUTO / OFF） |
| `cmake/DetectAtomicSupport.cmake` | 硬件原子 RMW 指令检测（`mcu_units_detect_atomic_support`） |
| `cmake/CreateModule.cmake` | `McuUnitsAddModule()` 工厂函数 |
| `lib/CMakeLists.txt` | 全部模块注册（`add_subdirectory` 列表） |
| `lib/<name>/CMakeLists.txt` | 单个模块构建脚本 |
| `docs/USAGE.md` | 使用说明书（消费者视角） |
| `docs/ADD_MODULE.md` | 本指南（模块开发者视角） |

---

*本指南随库同步更新。如遇问题，请查看 `docs/USAGE.md` 与 `cmake/CreateModule.cmake` 的源码注释。*
