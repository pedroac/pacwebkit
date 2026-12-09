#!/usr/bin/env bash
# Usage: ./run.sh <stage> [MiniBrowser args] [URL]
set -euo pipefail
root=$(cd "$(dirname "$0")" && pwd)
stage=${1:?stage required}; shift
prefix=$root/install/$stage
browser=$(find "$prefix" -type f -name MiniBrowser -print -quit)
[ -n "$browser" ] || { echo "Not built: run ./build.sh $stage" >&2; exit 1; }
# GStreamer's GL video sink corrupts H.264 frames on this machine (NVIDIA).
# Set WEBKIT_GST_DISABLE_GL_SINK=0 to try it again.
export WEBKIT_GST_DISABLE_GL_SINK=${WEBKIT_GST_DISABLE_GL_SINK-1}
# Load only the NVIDIA graphics driver: otherwise Mesa and LLVM come along (about
# 13 MB per web process). Set __EGL_VENDOR_LIBRARY_FILENAMES yourself to override.
nvidia_egl=/usr/share/glvnd/egl_vendor.d/10_nvidia.json
if [ -f "$nvidia_egl" ] && [ -e /dev/nvidiactl ]; then
    export __EGL_VENDOR_LIBRARY_FILENAMES=${__EGL_VENDOR_LIBRARY_FILENAMES-$nvidia_egl}
fi
# Cache less in memory (the disk cache stays on). PAC_CACHE_MODEL=default turns this off.
export PAC_CACHE_MODEL=${PAC_CACHE_MODEL-document-browser}
# The JavaScript compiler (JIT) costs memory, but without it Facebook comments open slowly
# and leave a white gap. So only web processes started while less than this many MB are
# available go without. PAC_JIT_MIN_AVAILABLE=0 keeps it always; JSC_useJIT=0 or 1 forces.
export PAC_JIT_MIN_AVAILABLE=${PAC_JIT_MIN_AVAILABLE-1500}
# A web process that passes this many MB (swapped memory included) is ended, so it cannot take the desktop
# down. PAC_WEB_KILL_MB=0 turns this off.
export PAC_WEB_KILL_MB=${PAC_WEB_KILL_MB-2500}
# Streamed videos out of view for this many seconds give up their player (it is built again
# when they come back); 0 turns this off. One H.264 decoding thread: with two, videos often
# broke after a seek, which that rebuilding needs.
export PAC_RELEASE_VIDEO_AFTER=${PAC_RELEASE_VIDEO_AFTER-3}
export PAC_VIDEO_DECODER_THREADS=${PAC_VIDEO_DECODER_THREADS-1}
# WebKit empties the decoder when a streamed video runs out of data, which showed as grey
# blocks once more arrived. 0 stops that; PAC_VIDEO_DRAIN=1 brings it back.
export PAC_VIDEO_DRAIN=${PAC_VIDEO_DRAIN-0}
args=()
[ -f "$root/config/$stage.ini" ] && args=(--config-file="$root/config/$stage.ini")
LD_LIBRARY_PATH="$prefix/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" exec "$browser" "${args[@]}" "$@"
