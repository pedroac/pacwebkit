#!/usr/bin/env bash
# Usage: test/smoke.sh <stage> [URL]   -> writes build/<stage>-smoke.png
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
stage=${1:?stage required}
prefix=$root/install/$stage
export PKG_CONFIG_PATH=$prefix/lib/pkgconfig LD_LIBRARY_PATH=$prefix/lib
# GStreamer's GL video sink corrupts H.264 frames on this machine (NVIDIA).
# Set WEBKIT_GST_DISABLE_GL_SINK=0 to try it again.
export WEBKIT_GST_DISABLE_GL_SINK=${WEBKIT_GST_DISABLE_GL_SINK-1}
clang -o "$root/build/$stage-smoke" "$root/test/smoke.c" \
    $(pkg-config --cflags --libs wpe-webkit-2.0 wpe-platform-headless-2.0 libpng)
[ "$stage" = 1-html ] && export PAC_JS=0
"$root/build/$stage-smoke" "${2:-file://$root/test/page.html}" "$root/build/$stage-smoke.png"
