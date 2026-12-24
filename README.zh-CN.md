# android-bridge

基于 `std.gen` 的纯 Lin 零依赖 Android JNI C 胶水代码与 Kotlin 桥接生成器，附带支持 16KB 页对齐 Android 共享库（`.so`）的 Gradle/NDK 工程模板。

## 功能特性

- **100% 纯 Lin（`[pure]`）**：库源码零外部依赖，零 FFI / 原生导入。
- **强类型 `BridgeModel` 提取**：
  - 支持从 `std.gen.Snapshot`、语义 JSON 快照或直接从 Lin 源码读取 `@Export` 函数、`@ReprC` 结构体/枚举、`@Serialize` 结构体以及可选的 `@AndroidExport` / `@AndroidSkip` 注解。
  - 支持映射 `I8`/`I16`/`I32`/`I64`、`U8`/`U16`/`U32`/`U64`、`ISize`/`USize`、`F32`/`F64`、`Bool`、`String`、`List[U8]`（`ByteArray`）、`Unit`、裸指针、`@ReprC` 结构体/枚举以及 `@Serialize` 结构体。
  - 对不支持的类型、非 FFI 安全的 `@ReprC` 结构体字段（`SEM042`：`@ReprC` 结构体内的 `String`、`List[U8]` 或非 `@ReprC` 结构体/枚举）、泛型导出、代数枚举载荷、符号冲突及按值递归结构体字段（自引用请改用 `*Node` 等裸指针）输出带源码位置的 `std.gen` 诊断信息。
- **C JNI 胶水层（`<lib>_jni.c`）**：
  - 符合规范的 JNI 名称修饰（`_` -> `_1`、`.` -> `_`、`;` -> `_2`、`[` -> `_3`）。
  - 安全的 `jstring` UTF-8 封送（`GetStringUTFChars` / `ReleaseStringUTFChars`）与 `jbyteArray` 固定/释放（`GetByteArrayElements` / `ReleaseByteArrayElements(..., JNI_ABORT)`）。
  - 确定性拓扑排序的 `@ReprC` C 结构体 typedef、`@ReprC` 字段解组（`GetFieldID`）与 Kotlin 对象构造（`NewObject`）、`JNIEnv*` 异常辅助函数（`RuntimeException` / `IllegalArgumentException`）及 `JNI_OnLoad`。
- **地道 Kotlin 封装层（`<Class>.kt`）**：
  - 生成加载 `System.loadLibrary("<lib>")` 的 `object`（默认，带 `@JvmStatic external fun`）或 `class`（带 `companion object`）。
  - 生成 Kotlin `data class`（对 `ByteArray` 字段自动实现 `contentEquals`/`contentHashCode`）、带 `fromRaw(Int)` 的 `enum class`、Kotlin 关键字反引号转义以及安全强类型包装方法。
- **Android 15+ 16KB 页对齐入门模板（`templates/android/`）**：
  - 提供面向 `aarch64-android`（`arm64-v8a`，16KB `p_align = 0x4000`）与 `x86_64-android`（`x86_64`）的 `build.gradle.kts`、`CMakeLists.txt` 与 `build-android.sh`。

> **FFI 安全的 `@ReprC` 结构体字段**：为匹配 Lin 的 `SEM042` 规则，`@ReprC` 结构体只能包含 FFI 安全字段（基础类型、裸指针、嵌套 `@ReprC` 结构体与 `@ReprC` 整型枚举）。包含 `String` 或 `List[U8]`（`ByteArray`）的 Kotlin 数据类请使用 `@Serialize` 结构体，或直接将 `String` / `List[U8]` 作为顶层函数参数/返回值传递。

## 安装

使用 Lin 包管理器添加依赖并拉取：

```bash
lin add lin-community/android-bridge
lin fetch
```

## 配合 `[[generators]]`（`std.gen`）使用

在项目 `lin.toml` 中注册 `phase = "sem"` 生成器（先通过 `lin add lin-community/android-bridge` 添加依赖）：

```toml
[package]
name = "my_android_core"
entry = "src"

[[generators]]
name = "android_jni"
phase = "sem"
entry = "tools/android_gen.lin"
output = "android/generated"
```

创建 `tools/android_gen.lin`：

```lin
import android_bridge

pub fun Main() -> I64 {
	let opts = android_bridge.Options{
		packageName: "com.example.myapp"
		className: "CoreBridge"
		libName: "my_android_core"
	}
	android_bridge.RunCliWithOptions(opts)
}
```

也可以使用 `android_bridge.RunCli()` 或 `android_bridge.RunGenerator()`，支持通过环境变量（`LIN_ANDROID_PACKAGE`、`LIN_ANDROID_CLASS`、`LIN_ANDROID_LIB`、`LIN_ANDROID_C_OUT`、`LIN_ANDROID_KT_OUT`、`LIN_ANDROID_USE_OBJECT`）或 CLI 参数（`--package`、`--class`、`--lib`、`--c-out`、`--kt-out`、`--class-wrapper`、`--snapshot`、`--out-dir`、`--no-banner`）配置。

## 交叉编译 16KB 页对齐 Android `.so` 动态库

Lin 可原生交叉编译链接 Bionic 的 16KB 页对齐 Android 共享库，Lin 核心本身无需安装 Android NDK：

```bash
lin build . --target aarch64-android --shared -o src/main/jniLibs/arm64-v8a/liblin_bridge_core.so
lin build . --target x86_64-android  --shared -o src/main/jniLibs/x86_64/liblin_bridge_core.so
```

`templates/android/CMakeLists.txt` 会导入 `liblin_bridge_core.so` 并将生成的 `lin_bridge_jni.c` 垫片编译为 `liblin_bridge.so`，使 Kotlin 侧 `System.loadLibrary("lin_bridge")` 加载 JNI 入口并传递加载 Lin 核心 `.so`。完整 Android Library + CMake JNI 配置见 `templates/android/`（`build.gradle.kts`、`CMakeLists.txt`、`build-android.sh`）。

## 编程式 API

```lin
import android_bridge

pub fun Main() -> I64 {
	let opts = android_bridge.Options{
		packageName: "com.acme.app"
		className: "MathBridge"
		libName: "acme_math"
	}
	let src = """
		@Export("lin_add")
		@NoGC
		pub fun Add(a: I64, b: I64) -> I64 { a + b }
		"""
	let out = android_bridge.GenerateFromSource("src/math.lin", src, opts)
	Println(out.jniC)
	Println(out.kotlin)
	0
}
```

## 许可证

Apache-2.0。详见 [LICENSE](LICENSE)。
