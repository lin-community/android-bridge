cmake_minimum_required(VERSION 3.22.1)
project(lin_bridge_jni C)

set(LIN_LIB_NAME "lin_bridge" CACHE STRING "JNI library name loaded by System.loadLibrary(...) in Kotlin")
set(LIN_CORE_LIB_NAME "${LIN_LIB_NAME}_core" CACHE STRING "Base name of the prebuilt Lin shared library (without lib prefix)")
set(LIN_JNI_SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/generated/${LIN_LIB_NAME}_jni.c" CACHE FILEPATH "Path to generated JNI C glue (override if using a custom cOutFile subdirectory)")

# Import the prebuilt Lin-compiled shared library (16KB page-aligned lib<LIN_CORE_LIB_NAME>.so)
add_library(lin_core SHARED IMPORTED)
set_target_properties(lin_core PROPERTIES
    IMPORTED_LOCATION "${CMAKE_CURRENT_SOURCE_DIR}/src/main/jniLibs/${ANDROID_ABI}/lib${LIN_CORE_LIB_NAME}.so"
)

# Build the JNI shim as lib<LIN_LIB_NAME>.so so System.loadLibrary("<LIN_LIB_NAME>")
# resolves all Java_* JNI symbols and transitively loads lib<LIN_CORE_LIB_NAME>.so.
add_library(${LIN_LIB_NAME} SHARED
    ${LIN_JNI_SOURCE}
)

target_link_options(${LIN_LIB_NAME} PRIVATE
    "-Wl,-z,max-page-size=16384"
)

find_library(log-lib log)

target_link_libraries(${LIN_LIB_NAME}
    lin_core
    ${log-lib}
)
