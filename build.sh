#!/usr/bin/env bash
# Usage: ./build.sh <stage>        e.g. ./build.sh 1-html
# JOBS=n overrides parallelism; WEBKIT_SRC overrides the source tree. The Makefile also sets
# BUILD_DIR, ENGINE_PREFIX (compiled into the engine) and NO_INSTALL=1.
set -euo pipefail
root=$(cd "$(dirname "$0")" && pwd)
src=$(realpath "${WEBKIT_SRC:-$root/webkit}")
stage=${1:?stage required: $(cd "$root/stages" && ls | sed 's/\.cmake$//' | tr '\n' ' ')}
build=${BUILD_DIR:-$root/build/$stage}
prefix=${ENGINE_PREFIX:-$root/install/$stage}

# Unpatched sources would build an engine without any of the changes.
if git -C "$src" diff --quiet HEAD 2>/dev/null; then
    "$root/apply-patches.sh"
fi

launcher=()
if command -v ccache >/dev/null; then
    launcher=(-DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache)
fi

CC=clang CXX=clang++ cmake -S "$src" -B "$build" -G Ninja \
    -C "$root/stages/$stage.cmake" \
    -DPORT=WPE -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$prefix" \
    "${launcher[@]}"

# Default of 4 jobs: large files can need 1.5 GB or more each, and 6 jobs ran
# out of memory on a 7.5 GB machine.
# If memory runs out, have the OOM killer take the compiler before the desktop.
time choom -n 1000 -- cmake --build "$build" --parallel "${JOBS:-4}"
[ "${NO_INSTALL:-0}" = 1 ] && exit 0
# Remove the old files rather than overwrite them: a browser that is open keeps its own.
[ -d "$prefix" ] && find "$prefix" \( -name '*.so*' -o -path '*/libexec/*' -o -name MiniBrowser \) -type f -delete
# --strip drops debug symbols (about 40 MB); the build directory keeps them.
CMAKE_INSTALL_ALWAYS=1 cmake --install "$build" --strip >/dev/null
echo "Installed to $prefix"
