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
. "$root/settings.sh"
[ "${BUILD_ONLY:-0}" = 1 ] && exit 0
pac_run_capped "$work/pacweb" "$@"
