cmake_minimum_required(VERSION 3.22.1)
project(lin_bridge_jni C)

set(LIN_LIB_NAME "lin_bridge" CACHE STRING "Base name of the Lin shared library (without lib prefix)")
set(LIN_JNI_SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/generated/jni/${LIN_LIB_NAME}_jni.c" CACHE FILEPATH "Path to generated JNI C glue")

# Import the prebuilt Lin-compiled shared library (16KB page-aligned .so)
add_library(lin_core SHARED IMPORTED)
set_target_properties(lin_core PROPERTIES
    IMPORTED_LOCATION "${CMAKE_CURRENT_SOURCE_DIR}/src/main/jniLibs/${ANDROID_ABI}/lib${LIN_LIB_NAME}.so"
)

# Build the thin JNI shim linking against the Lin shared library
add_library(${LIN_LIB_NAME}_jni SHARED
    ${LIN_JNI_SOURCE}
)

target_link_options(${LIN_LIB_NAME}_jni PRIVATE
    "-Wl,-z,max-page-size=16384"
)

find_library(log-lib log)

target_link_libraries(${LIN_LIB_NAME}_jni
    lin_core
    ${log-lib}
)
