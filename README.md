# android-bridge

English | [简体中文](README.zh-CN.md)

Pure-Lin, zero-dependency `std.gen` Android JNI C glue & Kotlin bridge generator with a Gradle/NDK starter template for 16KB page-aligned Android shared libraries (`.so`).

## Features

- **100% Pure Lin (`[pure]`)**: Zero external dependencies and zero FFI/native imports in library source code.
- **Typed `BridgeModel` Extraction**:
  - Reads Lin `@Export` functions, `@ReprC` structs/enums, `@Serialize` structs, and optional `@AndroidExport` / `@AndroidSkip` annotations from `std.gen.Snapshot`, semantic JSON snapshots, or direct Lin source.
  - Maps `I8`/`I16`/`I32`/`I64`, `U8`/`U16`/`U32`/`U64`, `ISize`/`USize`, `F32`/`F64`, `Bool`, `String`, `List[U8]` (`ByteArray`), `Unit`, raw pointers, `@ReprC` structs/enums, and `@Serialize` structs.
  - Emits source-mapped `std.gen` diagnostics for unsupported types, non-FFI-safe `@ReprC` struct fields (`SEM042`: `String`, `List[U8]`, or non-`@ReprC` structs/enums inside `@ReprC` structs), generic exports, algebraic enum payloads, symbol collisions, and recursive by-value struct fields (use a raw pointer such as `*Node` for self-references).
- **C JNI Glue (`<lib>_jni.c`)**:
  - Specification-compliant JNI name mangling (`_` -> `_1`, `.` -> `_`, `;` -> `_2`, `[` -> `_3`).
  - Safe `jstring` UTF-8 marshaling (`GetStringUTFChars` / `ReleaseStringUTFChars`) and `jbyteArray` pinning/release (`GetByteArrayElements` / `ReleaseByteArrayElements(..., JNI_ABORT)`).
  - Deterministic topological `@ReprC` C struct typedefs, `@ReprC` struct field unmarshaling (`GetFieldID`) and Kotlin object construction (`NewObject`), `JNIEnv*` exception helpers (`RuntimeException` / `IllegalArgumentException`), and `JNI_OnLoad`.
- **Idiomatic Kotlin Wrapper (`<Class>.kt`)**:
  - `object` (default, with `@JvmStatic external fun`) or `class` (with `companion object`) loading `System.loadLibrary("<lib>")`.
  - Kotlin `data class` (with `contentEquals`/`contentHashCode` for `ByteArray` fields), `enum class` with `fromRaw(Int)`, Kotlin keyword backtick escaping, and safe typed wrapper methods.
- **Async coroutines & GlobalRef callbacks (`@AndroidExport(async = true)` / `@AndroidCallback`)**:
  - JNI C glue saves `JavaVM*` (`g_lin_jvm`), guards callbacks with `AttachCurrentThread` / `DetachCurrentThread`, manages listener lifetimes via `NewGlobalRef` / `DeleteGlobalRef`, and checks/clears pending exceptions (`ExceptionCheck` / `ExceptionClear`).
  - Kotlin wrapper emits `suspend fun` backed by `withContext(Dispatchers.IO)` and `suspendCancellableCoroutine`, plus `AutoCloseable` listener handles with `AtomicBoolean` double-close guards.
- **Android 15+ 16KB Page-Aligned Starter Template (`templates/android/`)**:
  - `build.gradle.kts`, `CMakeLists.txt`, and `build-android.sh` targeting `aarch64-android` (`arm64-v8a`, 16KB `p_align = 0x4000`) and `x86_64-android` (`x86_64`).

> **FFI-safe `@ReprC` struct fields**: Matching Lin's `SEM042` rules, `@ReprC` structs must only contain FFI-safe fields (primitives, raw pointers, nested `@ReprC` structs, and `@ReprC` integer enums). Use `@Serialize` structs for Kotlin data classes containing `String` or `List[U8]` (`ByteArray`), or pass `String` / `List[U8]` directly as top-level function parameters/returns.

## Installation

Requires Lin `>= 0.22.0`.

```toml
[dependencies]
"lin-community/android-bridge" = "0.1.10"
```

```bash
lin fetch
```

## Usage with `[[generators]]` (`std.gen`)

Register a `phase = "sem"` generator in your project's `lin.toml`:

```toml
[package]
name = "my_android_core"
version = "0.1.0"
entry = "src"

[dependencies]
"lin-community/android-bridge" = "0.1.10"

[[generators]]
name = "android_jni"
phase = "sem"
entry = "tools/android_gen.lin"
output = "android/generated"
```

Create `tools/android_gen.lin`:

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

Or use `android_bridge.RunCli()` / `android_bridge.RunGenerator()`, configurable via environment variables (`LIN_ANDROID_PACKAGE`, `LIN_ANDROID_CLASS`, `LIN_ANDROID_LIB`, `LIN_ANDROID_C_OUT`, `LIN_ANDROID_KT_OUT`, `LIN_ANDROID_USE_OBJECT`) or CLI flags (`--package`, `--class`, `--lib`, `--c-out`, `--kt-out`, `--class-wrapper`, `--snapshot`, `--out-dir`, `--no-banner`).

## Cross-Compiling 16KB-Aligned Android `.so` Libraries

Lin natively cross-compiles 16KB page-aligned Bionic-linked Android shared libraries with zero Android NDK needed for the Lin core itself:

```bash
lin build . --target aarch64-android --shared -o src/main/jniLibs/arm64-v8a/liblin_bridge_core.so
lin build . --target x86_64-android  --shared -o src/main/jniLibs/x86_64/liblin_bridge_core.so
```

`templates/android/CMakeLists.txt` imports `liblin_bridge_core.so` and builds the generated `lin_bridge_jni.c` shim into `liblin_bridge.so`, so Kotlin's `System.loadLibrary("lin_bridge")` loads the JNI entrypoints and transitively loads the Lin core `.so`. See `templates/android/` (`build.gradle.kts`, `CMakeLists.txt`, `build-android.sh`) for the complete Android Library + CMake JNI setup.

## Android 16KB Page Alignment & JNI/Gradle Troubleshooting

| Symptom / Error | Root Cause | Resolution / Workaround |
| --- | --- | --- |
| `UnsatisfiedLinkError: dlopen failed: cannot locate symbol "__libc_start_main"` on `System.loadLibrary()` | Older toolchains (e.g. Lin `0.21.0`) emitted a dead `_start` stub and a spurious `.rela.dyn` dynamic relocation for glibc's `__libc_start_main` in `aarch64-android` / `x86_64-android` `--shared` builds, which Android Bionic `libc.so` does not provide. | Upgrade to Lin `>= 0.22.0`. If building on an older toolchain, rewrite the `.rela.dyn` relocation referencing `__libc_start_main` to `R_AARCH64_NONE` / `R_X86_64_NONE` (`0`) and verify with `llvm-readelf --relocs --dyn-syms lib<name>.so \| grep __libc_start_main`. |
| Android 15+ rejects `.so` (`LOAD segment not aligned at 16384`) | Native shared library ELF `LOAD` segments lack 16KB (`0x4000`) alignment, or APK packages `.so` compressed. | Enable `-DANDROID_SUPPORT_FLEXIBLE_PAGE_SIZES=ON` and `-Wl,-z,max-page-size=16384` in `CMakeLists.txt`, plus `packaging { jniLibs { useLegacyPackaging = false } }` in `build.gradle.kts`. Verify with `llvm-readelf -l lib<name>.so` and `zipalign -c -P 16 -v 4 app.apk`. |
| `UnsatisfiedLinkError: dlopen failed: library "lib<name>_core.so" not found` | Prebuilt Lin core `.so` is missing from `src/main/jniLibs/<abi>/`, ABI is filtered out, or `LIN_CORE_LIB_NAME` mismatches. | Place both `arm64-v8a` and `x86_64` builds under `src/main/jniLibs/<abi>/lib<name>_core.so`, confirm `abiFilters` includes them, and match `LIN_CORE_LIB_NAME` in `CMakeLists.txt`. |
| `UnsatisfiedLinkError: No implementation found for ...` | Package, class, `useObject` (`object` vs `class`), or method name diverged between Kotlin and generated C `Java_<pkg>_<Class>_<method>`. | Ensure `Options.packageName`, `className`, and `useObject` match the Kotlin caller, re-run the `std.gen` generator, and check JNI mangling (`_` -> `_1`, `.` -> `_`). |
| `SEM042` / unsupported `@ReprC` struct field diagnostic | `@ReprC` structs cannot contain `String`, `List[U8]`, or non-`@ReprC` structs/enums across the C ABI. | Switch to `@Serialize` for Kotlin data classes containing `String` or `ByteArray`, or pass them directly as top-level exported function parameters/returns. |
| CMake cannot find generated `<lib>_jni.c` | `[[generators]]` `output` directory or custom `cOutFile` differs from `LIN_JNI_SOURCE` in `CMakeLists.txt`. | Pass `-DLIN_JNI_SOURCE=...` to CMake (or align `[[generators]]` `output = "android/generated"`) and include the Kotlin output directory in `sourceSets.main.kotlin.srcDirs`. |

## Programmatic API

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

## License

Apache-2.0. See [LICENSE](LICENSE).
