#!/usr/bin/env bash
# Usage: ./run.sh <stage> [MiniBrowser args] [URL]
set -euo pipefail
root=$(cd "$(dirname "$0")" && pwd)
stage=${1:?stage required}; shift
prefix=$root/install/$stage
browser=$(find "$prefix" -type f -name MiniBrowser -print -quit)
[ -n "$browser" ] || { echo "Not built: run ./build.sh $stage" >&2; exit 1; }
. "$root/settings.sh"
# Cache less in memory (the disk cache stays on). PAC_CACHE_MODEL=default turns this off.
export PAC_CACHE_MODEL=${PAC_CACHE_MODEL-document-browser}
args=()
[ -f "$root/config/$stage.ini" ] && args=(--config-file="$root/config/$stage.ini")
LD_LIBRARY_PATH="$prefix/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" exec "$browser" "${args[@]}" "$@"
