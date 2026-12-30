# McuUnits 使用说明书

> McuUnits 是一个模块化的 C++ 库，面向 STM32 / FreeRTOS 嵌入式开发。
> 本说明书介绍如何在你的工程中使用该库、如何按需链接模块、如何工作 FreeRTOS 自动检测。

---

## 1. 简介

McuUnits（模块化工具库）把常用的嵌入式 C++ 基础设施拆分成一组**相互独立、按需链接**的模块：

- **内存管理**：`XMemory`（智能指针、容器、两阶段构造）
- **容器**：`XContainer`（循环缓冲区、RingBuffer、XString、XVector 等）
- **并发/任务**：`OsHelper`（事件循环、线程、互斥锁、信号量、流缓冲、超时等，依赖 FreeRTOS）
- **协程**：`XCoroutine`（协程任务/生成器/异步生成器）
- **对象系统**：`WObject`（信号槽/元对象）
- **设计模式**：`XDesignPattern`（责任链模式）
- **工具**：`XTools`、`XGlobal`、`XAtomic`、`XMath` 等底层基础
- **外设抽象**：`IO`、`CHAR_DEV`、`XBus`、`XButton`、`XCallable`、`TaskBase`

每个模块由**一个独立的 CMake 目标**表示（静态库或 INTERFACE 库），依赖通过 CMake 的 `PUBLIC`/`INTERFACE` 链接关系自动传播。你只需要链接你用到的模块，其余依赖会自动处理。

---

## 2. 系统要求

| 项目 | 要求 |
|------|------|
| CMake | 3.22 及以上（推荐 3.25+，用于 `CONFIGURE_DEPENDS` 等现代特性） |
| 编译器 | C++20 及以上（库内代码基于 C++20/23 编写；库统一声明 `cxx_std_20`，自动传播） |
| 宿主工程 | STM32CubeMX 生成的工程（推荐）或任何基于 CMake 的 C++ 工程 |

> 说明：库本身被设计为以 `add_subdirectory()` 方式被宿主工程引用，不提供 `install()` / `export()`。

---

## 3. 快速开始

### 3.1 在你的工程中引入

在宿主工程的根 `CMakeLists.txt` 中加入（下面假设库位于 `~/Library/McuUnits`）：

```cmake
set(McuUnitsPATH "$ENV{HOME}/Library/McuUnits")
add_subdirectory(${McuUnitsPATH} ${CMAKE_BINARY_DIR}/McuUnits)
```

> 如果库不在 `~/Library/McuUnits`，把 `McuUnitsPATH` 指向你的库路径即可。
> 关键点：**不要**在库内部再做 `add_subdirectory`——库是被动消费的。

### 3.2 链接库

#### 方式一：链接伞形目标 `Units`（默认，最省心）

```cmake
target_link_libraries(${CMAKE_PROJECT_NAME} PRIVATE Units)
```

`Units` 是链接全部模块的**伞形目标**（向后兼容旧工程的默认行为）。它会把全部 17 个模块以及它们的依赖传播给你。

#### 方式二：只链接你需要的模块（推荐，按需链接）

```cmake
# 例如只需要容器 + 内存 + 工具
target_link_libraries(${CMAKE_PROJECT_NAME} PRIVATE XContainer XMemory XTools)
```

你只需要列出**直接使用的模块**；它们之间的依赖（如 `XContainer` 依赖 `XMemory` / `XTools` / `XGlobal`）会自动传播，无需手动枚举。

> 注意：`Units` 伞形目标可以通过 `-DMcuUnits_ENABLE_UMBRELLA=OFF` 关闭构建（见 §5.1）。

### 3.3 使用头文件

库的头文件以 `<xxx.hpp>` 形式通过角括号包含，例如：

```cpp
#include <xmemory.hpp>        // XMemory
#include <xcontainer.hpp>     // XContainer
#include <xcoroutinetask.hpp> // XCoroutine
#include <xthread.hpp>        // OsHelper（FreeRTOS）
```

头文件的包含路径由对应模块自动传播，无需手动添加 `-I`。

---

## 4. 模块一览表

| 目录 | 目标名 | 类型 | 依赖（PUBLIC） | FreeRTOS |
|------|--------|------|---------------|----------|
| `lib/xglobal` | `XGlobal` | 静态库 | — | — |
| `lib/tools` | `XTools` | INTERFACE | `XGlobal` | — |
| `lib/xtuplehelper` | `XTupleHelper` | INTERFACE | `XTools` | — |
| `lib/xatomic` | `XAtomic` | 静态库 | `XGlobal` | — |
| `lib/xmath` | `XMath` | INTERFACE | — | — |
| `lib/xcoroutine` | `XCoroutine` | INTERFACE | `XGlobal XAtomic XMemory XContainer` | **ON** |
| `lib/wobject` | `WObject` | 静态库 | `XGlobal` | — |
| `lib/char_dev` | `CHAR_DEV` | INTERFACE | — | — |
| `lib/memory` | `XMemory` | INTERFACE | `XGlobal XTools` | **ON** |
| `lib/xcontainer` | `XContainer` | 静态库 | `XGlobal XTools XMemory` | **ON** |
| `lib/designpattern` | `XDesignPattern` | INTERFACE | `XGlobal XTools` | — |
| `lib/io` | `IO` | 静态库 | `XGlobal` | — |
| `lib/bus` | `XBus` | 静态库 | `XTools IO CHAR_DEV` | — |
| `lib/button` | `XButton` | 静态库 | `XContainer XMemory WObject` | **ON** |
| `lib/xcallable` | `XCallable` | INTERFACE | `XMemory` | **ON** |
| `lib/oshelper` | `OsHelper` | 静态库 | `XGlobal XTools XAtomic XMemory XContainer XCallable` | **ON** |
| `lib/taskbase` | `TaskBase` | 静态库 | `OsHelper` | **ON** |

### 模块简介

| 模块 | 主要内容 |
|------|---------|
| `XGlobal` | 基础类型、处理器检测、`xclasshelpermacros.hpp`（`W_DISABLE_COPY` 等宏） |
| `XTools` | 类型工具：`xtypetraits.hpp`（`is_tuple_v`、`std::tuple` 操作）、`xutility.hpp`、`xoverload.hpp`、`xscopeguard.hpp`、`xdecorator.hpp` |
| `XTupleHelper` | 基于 `XTools` 的 tuple 辅助函数 |
| `XAtomic` | 原子操作封装（`XAtomicInt` 等），基于 `xgenericatomic.hpp` / `xatomic_cxx11.hpp` |
| `XMath` | 数学与哈希：`xmath.hpp`（Range）、`xmd5.hpp` |
| `XCoroutine` | 协程任务/生成器/异步生成器（`XCoroTask`、`XGenerator`、`XAsyncGenerator`） |
| `WObject` | 元对象/信号槽系统（`WObject`、`WMetaObject`、`WSignals`） |
| `CHAR_DEV` | 字符设备抽象基类（`CharDevBase`） |
| `XMemory` | 内存管理：`XAllocator`、`XDeleter`、`XUniquePtr`、`XSharedPtr`、`XVector`、`XTwoPhaseConstruction` 等 |
| `XContainer` | 容器与字符串：`CircularBuffer`、`RingBuffer`、`XString`、`XStringVector`、`XVector`、`XDeque`、`XMultimap` 等 |
| `XDesignPattern` | 设计模式：责任链模式（`XCOR`） |
| `IO` | 外设抽象：GPIO 基类（`AbstractGPIO`） |
| `XBus` | 总线抽象：I2C（`AbstractIIC`）等 |
| `XButton` | 按键抽象（基于 `WObject` / `XContainer`） |
| `XCallable` | 类型擦除可调用对象（`XCallableHelper`） |
| `OsHelper` | 操作系统辅助：`EventLoop`、`XThread`、`Mutex`、`Semaphore`、`CriticalArea`、`StreamBuffer`、`Timeout`、`CoroAwaiter` 等（依赖 FreeRTOS） |
| `TaskBase` | 基于 `OsHelper` 的任务基类（`xtaskbase.hpp`） |

---

## 5. 伞形目标 `Units`

### 5.1 伞形目标开关

伞形目标 `Units` 默认开启。可以通过缓存变量关闭：

```bash
cmake -B build -DMcuUnits_ENABLE_UMBRELLA=OFF
```

关闭后，`Units` 目标不会创建，消费者必须手动链接具体模块（推荐做法）。

### 5.2 为什么保留伞形目标

- 向后兼容：旧工程直接 `target_link_libraries(... Units)` 即可继续构建。
- 新工程推荐按需链接（见 §3.2 方式二），减少不必要的模块与依赖。

---

## 6. FreeRTOS 自动检测

### 6.1 默认行为（AUTO）

库会在配置阶段自动检测 FreeRTOS 是否可用，按以下顺序尝试三种方法（任一命中即启用）：

1. **工程中存在名为 `FreeRTOS` 的库目标**（例如 STM32CubeMX 生成的 `FreeRTOS` OBJECT 库）；
2. **父工程目标的 `COMPILE_DEFINITIONS` 中包含 `USE_FREERTOS`**；
3. **从项目根目录（`${CMAKE_SOURCE_DIR}`）递归查找 `FreeRTOS.h`**：先排除 `build/`、`.git/` 等构建输出与版本控制目录；若第一阶段没有找到（例如 FetchContent 把 FreeRTOS 拉到 `build/_deps/` 下），再回退到整个项目根目录搜索（仅跳过 `.git/`）。

### 6.2 强制关闭

可以通过缓存变量覆盖 AUTO 行为（只能强制关闭，不能强制开启）：

```bash
# 强制关闭（不启用任何 FreeRTOS 宏；`OsHelper` 等模块将退化为非 FreeRTOS 实现）
cmake -B build -DMcuUnits_USE_FREERTOS=OFF
```

> 注意：**不再支持 `McuUnits_USE_FREERTOS=ON`**。FreeRTOS 不应被强制定义/启用——如果用户没有添加 FreeRTOS，库不得启用任何 FreeRTOS 相关宏。如此做只会导致编译失败，而且会掩盖真实的检测问题。FreeRTOS 会在检测到时自动启用。

### 6.3 宏如何传播

检测成功时：

- 库内部创建一个名为 `McuUnitsFreertosSupport` 的 **INTERFACE 库**，定义 `USE_FREERTOS` 宏；
- 链接该库的模块会自动继承宏、FreeRTOS 头文件路径，以及 `stm32cubemx` 的全部包含目录（如果宿主工程存在该目标）；
- `USE_FREERTOS` 宏会以 `PUBLIC` 方式传播给**链接了该模块的消费者**，因此你在应用代码中 `#if defined(USE_FREERTOS)` 也能正确看到它。

> 注意：`McuUnitsFreertosSupport` 只承载宏与包含目录，不链接 `FreeRTOS` 目标本身（FreeRTOS 是 OBJECT 库，静态库不能直接链接它；它的对象文件由宿主工程自行链接）。

### 6.4 宏与头文件的关系

库内所有 FreeRTOS 相关代码都用 `#if defined(FREERTOS) || defined(USE_FREERTOS)` 守卫。启用宏后：

- `XMemory` 的 `XAllocator` 切换为 `pvPortMalloc` 分配器。但仅当宏启用 **且** `configSUPPORT_DYNAMIC_ALLOCATION > 0` 时；若宏启用但 `configSUPPORT_DYNAMIC_ALLOCATION == 0`，`XMemory` 自动回退到标准库 `malloc`/`free`（保证任何配置下都能编译，由 `xmemory.hpp` 内 `XPrivate::x_alloc`/`XPrivate::x_free` 收口处理）；
- `OsHelper` 的 `EventLoop`、`Mutex`、`Semaphore`、`XThread` 等启用 FreeRTOS 实现；
- `XCoroutine` 的协程分配器同样切换到 FreeRTOS 分配。

关闭宏后，这些模块退化为非 FreeRTOS 实现（仍然可以编译，但功能受限）。

---

## 7. 按需链接单个模块（推荐）

### 7.1 原理

- 每个模块是一个独立目标，使用 `EXCLUDE_FROM_ALL` 创建。
- `ninja`（默认构建目标）**不会**编译任何未被链接的模块——只有你链接的模块及其传递依赖才会被构建。
- 依赖通过 `PUBLIC`/`INTERFACE` 链接关系自动传播，你无需手动列出传递依赖。

### 7.2 示例

```cmake
# 只用容器与内存
target_link_libraries(app PRIVATE XContainer XMemory)
# 编译时只会构建 XGlobal / XTools / XMemory / XContainer（及其传递依赖）
```

```cmake
# 只用协程（自动拉入 XGlobal / XAtomic / XMemory / XContainer）
target_link_libraries(app PRIVATE XCoroutine)
```

```cmake
# 只用事件循环与线程（自动拉入 OsHelper 及全部依赖）
target_link_libraries(app PRIVATE OsHelper TaskBase)
```

### 7.3 伞形目标与按需链接的关系

- 伞形目标 `Units` = 链接全部 17 个模块，等价于“全部模块的合取”。
- 关闭伞形目标后（`-DMcuUnits_ENABLE_UMBRELLA=OFF`），必须手动链接具体模块。
- 无论是否关闭伞形目标，按需链接的依赖传播机制完全一样。

---

## 8. 目录约定

```
McuUnits/
├── CMakeLists.txt            # 根：守卫式 project()、FreeRTOS 检测、内部支持库、add_subdirectory(lib)、伞形目标
├── cmake/
│   ├── DetectFreertos.cmake  # FreeRTOS 自动检测函数（mcu_units_detect_freertos）
│   ├── DetectAtomicSupport.cmake # 硬件原子指令检测函数（mcu_units_detect_atomic_support）
│   └── CreateModule.cmake    # 模块工厂函数（McuUnitsAddModule）
├── docs/
│   ├── USAGE.md              # 本文件（使用说明书）
│   └── ADD_MODULE.md         # 添加模块说明书
├── lib/
│   ├── CMakeLists.txt        # 全部模块的 add_subdirectory 注册表
│   └── <module>/
│       ├── CMakeLists.txt    # 用 McuUnitsAddModule() 声明模块
│       ├── inc/              # 公开头文件（通过 <xxx.hpp> 引用）
│       └── src/              # 实现文件（静态库模块才有）
└── README.md
```

**约定**：

- 每个 `lib/<name>/` 目录就是一个模块，对应一个 CMake 目标。
- 公开头文件放在 `inc/`，以 `<xxx.hpp>` 形式通过角括号引用。
- 源文件放在 `src/`（静态库模块），源目录以 `PRIVATE` 包含目录暴露，不传播给消费者。
- `src/` 下的内部头文件（如 `wobject_p.hpp`、`xabstractthread_p.hpp`）通过 `"..."` 相对包含，不传播给消费者。

---

## 9. 已知限制与注意事项

1. ~~**`XDesignPattern` 的 `cor.hpp` 存在潜在编译隐患**~~：~~`cor.hpp` 使用了 `is_tuple_v`（定义在 `xtypetraits.hpp`，即 `XTools`），但没有 `#include <xtypetraits.hpp>`。~~ **已修复**：`cor.hpp` 已补充 `#include <xtypetraits.hpp>`（`XTools` 已通过 `LINK_LIB` 声明传播，无需额外操作）。

2. **`XCoroutine` 的 private 头文件在 `inc/private/` 下**：公开头文件通过 `<private/xxx.hpp>` 引用（例如 `xcoroutinetask.hpp` → `<private/taskpromise.hpp>`）。因此 `inc` 必须是公开包含目录，`inc/private` 不单独作为包含目录。

3. **`WObject` 的 `wobjectdefs_impl.hpp` 在 `inc/` 下**：它是一个“内部实现头”，但由于被 `wobjectdefs.hpp` 引用，必须位于公开包含目录中。

4. **独立构建（standalone）在宿主编译器上受 `constexpr` 影响**：库在以 `arm-none-eabi-gcc` 等嵌入式工具链下构建完全正常；若以 AppleClang/libc++ 直接作为根工程构建，`XCallable` 及依赖它的模块（`OsHelper`）会因 `std::shared_ptr` 的析构不具备 `constexpr` 特性而报错（这是 libc++ 的已知限制，与本库架构无关）。**这不影响通过 `add_subdirectory()` 被宿主工程消费的场景。**

5. **`WObject` 的 `wobjectdefs_impl.hpp` 内含 `#error` 守卫**：请勿直接包含它；请通过 `wobject.hpp` / `wobjectdefs.hpp` 使用。

6. **`XAtomic` 的硬件原子回退实现按架构条件编译**：`lib/xatomic/src/atomic_builtins.c`（GCC `__atomic_*` builtin 的回退实现，基于 PRIMASK 临界区）**仅在没有硬件原子 RMW 指令的架构上编译**——目前只有 armv6-M（Cortex-M0 / M0+）需要它；M3 / M4 / M7 / M23 / M33 / M55 / M85 等 armv7-M 及以后架构由编译器/libstdc++ 自带硬件实现。库在配置阶段通过 `cmake/DetectAtomicSupport.cmake` 检测目标架构（`MCU_UNITS_HAS_HARDWARE_ATOMICS`），并据此决定该文件是否进入 `libXAtomic.a`。文件本身再通过 `#if defined(__ARM_ARCH_6M__)` 做一层宏隔离（非 armv6-M 时退化为空 TU）。独立构建时该文件仅通过该机制决定是否编译，消费工程无需额外操作。

7. **`XMemory` 分配器的回退行为（已确认保留）**：在 `configSUPPORT_DYNAMIC_ALLOCATION == 0` 时，不再报错而是回退到 `malloc`/`free`。这样在 FreeRTOS 启用但关闭动态分配的配置下仍能正常编译；调用方应自行确认目标板上是否提供了 `malloc`/`free`（newlib 提供），若在不支持标准库分配的环境使用，请显式避免使用 `XMemory`。

---

## 10. 常见问题

### Q1. 我关闭了伞形目标，但编译时找不到 `OsHelper` 等模块。

A：确认在 `lib/CMakeLists.txt` 中已注册该模块，且在你的 `target_link_libraries` 中显式链接了该模块目标（例如 `OsHelper`）。依赖会自动传播。

### Q2. 我添加了一个新模块，但链接时找不到它。

A：三步检查：(1) `lib/CMakeLists.txt` 中已 `add_subdirectory(<name>)`；(2) `CMakeLists.txt` 中 `McuUnitsAddModule(NAME <目标名> ...)` 已正确声明；(3) 你链接的目标名与 `NAME` 参数一致。

### Q3. `USE_FREERTOS` 宏没有传播到我的代码。

A：确认你链接的是一个 **`FREERTOS ON`** 的模块（如 `OsHelper`、`XMemory`、`XCoroutine` 等），或直接链接伞形目标 `Units`。非 FreeRTOS 模块（如 `XGlobal`、`XTools`）不会传播该宏——这是预期行为。

### Q4. 我想强制开启 FreeRTOS，但宏没生效。

A：**不再支持强制开启**（`-DMcuUnits_USE_FREERTOS=ON` 已被移除）。FreeRTOS 不应该被强制定义/启用——如果用户没有添加 FreeRTOS，宏被错误定义只会导致编译失败。请确认宿主工程确实添加了 FreeRTOS（含 `FreeRTOS.h` 与 `FreeRTOSConfig.h`），库会在配置阶段自动检测并启用 `USE_FREERTOS`。若确实不需要 FreeRTOS，可用 `-DMcuUnits_USE_FREERTOS=OFF` 强制关闭。

### Q5. 为什么我的构建比以前慢/快？

A：`EXCLUDE_FROM_ALL` 使模块默认不再被全部构建。如果你链接了伞形目标 `Units`，仍会构建全部模块；如果你按需链接，只会构建需要的部分。
