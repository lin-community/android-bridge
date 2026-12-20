#!/usr/bin/env bash
set -euo pipefail

# Build 16KB page-aligned Android shared libraries (.so) from a Lin project
# and place them into Gradle's standard jniLibs/<abi>/ layout.

LIN_BIN="${LIN_BIN:-lin}"
LIN_PROJECT="${1:-.}"
LIB_NAME="${LIB_NAME:-lin_bridge}"
OUT_ROOT="${OUT_ROOT:-src/main/jniLibs}"

ARM64_DIR="${OUT_ROOT}/arm64-v8a"
X86_64_DIR="${OUT_ROOT}/x86_64"

mkdir -p "${ARM64_DIR}" "${X86_64_DIR}"

echo "[android-bridge] Building arm64-v8a (aarch64-android, 16KB-aligned)..."
"${LIN_BIN}" build "${LIN_PROJECT}" \
    --target aarch64-android \
    --shared \
    -o "${ARM64_DIR}/lib${LIB_NAME}.so"

echo "[android-bridge] Building x86_64 (x86_64-android)..."
"${LIN_BIN}" build "${LIN_PROJECT}" \
    --target x86_64-android \
    --shared \
    -o "${X86_64_DIR}/lib${LIB_NAME}.so"

echo "[android-bridge] Built:"
ls -lh "${ARM64_DIR}/lib${LIB_NAME}.so" "${X86_64_DIR}/lib${LIB_NAME}.so"
