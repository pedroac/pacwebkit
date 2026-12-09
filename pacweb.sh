#!/usr/bin/env bash
# Builds pacweb against a pacwebkit engine and runs it.
# Usage: ./pacweb.sh [address or search words]...
# STAGE picks the engine (default 4-games), PACWEB the pacweb sources.
set -euo pipefail
root=$(cd "$(dirname "$0")" && pwd)
stage=${STAGE:-4-games}
prefix=$root/install/$stage
src=$(realpath "${PACWEB:-$HOME/Projects/pac/pacweb}")
work=$root/build/pacweb-$stage
[ -f "$prefix/lib/pkgconfig/wpe-webkit-2.0.pc" ] || { echo "Not built: run ./build.sh $stage" >&2; exit 1; }

# A copy, so the build in the pacweb folder is left alone.
mkdir -p "$work"
cp -ruL "$src/Makefile" "$src/src" "$src/data" "$src/pacommon" "$work/"
# Rebuild everything when the engine was reinstalled.
[ "$prefix/lib/libWPEWebKit-2.0.so" -nt "$work/pacweb" ] && rm -rf "$work/build" "$work/pacweb"
# A web process starts freeing memory early: at a third of this limit, hard at half.
# PAC_LIMIT=2048 ./pacweb.sh gives pacweb's own limit back.
limit=${PAC_LIMIT:-600}
[ "$(cat "$work/limit" 2>/dev/null)" = "$limit" ] || rm -rf "$work/build" "$work/pacweb"
PKG_CONFIG_PATH=$prefix/lib/pkgconfig make -s -C "$work" \
    CFLAGS="-Os -Wall -Wextra -DWEB_MEMORY_LIMIT=$limit" \
    DATADIR="$work/data" LDFLAGS="-s -Wl,-rpath,$prefix/lib" >&2
echo "$limit" > "$work/limit"

# WebKit's own processes need this too, or they would load the system's engine.
export LD_LIBRARY_PATH="$prefix/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
# H.264 frames are corrupted by GStreamer's GL sink on this machine.
export WEBKIT_GST_DISABLE_GL_SINK=${WEBKIT_GST_DISABLE_GL_SINK-1}
# Load only the NVIDIA graphics driver: otherwise Mesa and LLVM come along (about
# 13 MB per web process). Set __EGL_VENDOR_LIBRARY_FILENAMES yourself to override.
nvidia_egl=/usr/share/glvnd/egl_vendor.d/10_nvidia.json
if [ -f "$nvidia_egl" ] && [ -e /dev/nvidiactl ]; then
    export __EGL_VENDOR_LIBRARY_FILENAMES=${__EGL_VENDOR_LIBRARY_FILENAMES-$nvidia_egl}
fi
# The JavaScript compiler (JIT) costs memory, but without it Facebook comments open slowly
# and leave a white gap. So only web processes started while less than this many MB are
# available go without. PAC_JIT_MIN_AVAILABLE=0 keeps it always; JSC_useJIT=0 or 1 forces.
export PAC_JIT_MIN_AVAILABLE=${PAC_JIT_MIN_AVAILABLE-1500}
# A web process that passes this many MB (swapped memory included) is ended, so it cannot take the desktop
# down; pacweb then offers Ctrl+R. PAC_WEB_KILL_MB=0 turns this off.
export PAC_WEB_KILL_MB=${PAC_WEB_KILL_MB-2500}
# Streamed videos out of view for this many seconds give up their player (it is built again
# when they come back); 0 turns this off. One H.264 decoding thread: with two, videos often
# broke after a seek, which that rebuilding needs.
export PAC_RELEASE_VIDEO_AFTER=${PAC_RELEASE_VIDEO_AFTER-3}
export PAC_VIDEO_DECODER_THREADS=${PAC_VIDEO_DECODER_THREADS-1}
# WebKit empties the decoder when a streamed video runs out of data, which showed as grey
# blocks once more arrived. 0 stops that; PAC_VIDEO_DRAIN=1 brings it back.
export PAC_VIDEO_DRAIN=${PAC_VIDEO_DRAIN-0}
[ "${BUILD_ONLY:-0}" = 1 ] && exit 0
# Past this much RAM (all of pacweb's processes together), Linux moves what was not used
# lately into swap, compressed RAM (zram) here, and brings it back when touched.
# PAC_RAM_HIGH=0 turns this off, for example if pages stutter.
high=${PAC_RAM_HIGH-1500M}
if [ "$high" != 0 ] && systemd-run --user --scope -q true 2>/dev/null; then
    exec systemd-run --user --scope -q --expand-environment=no -p MemoryHigh="$high" -- "$work/pacweb" "$@"
fi
exec "$work/pacweb" "$@"
