#!/usr/bin/env bash
# Applies patches/ to the WebKit sources. Safe to run again: it does nothing when they are
# already there, and refuses when the sources hold any other change.
set -euo pipefail
root=$(cd "$(dirname "$0")" && pwd)
src=$(realpath "${WEBKIT_SRC:-$root/webkit}")
[ -f "$src/CMakeLists.txt" ] || { echo "No WebKit sources: git submodule update --init --depth 1" >&2; exit 1; }

if git -C "$src" diff --quiet HEAD; then
    git -C "$src" apply "$root"/patches/*.patch
    echo "Patches applied."
    exit 0
fi

# Changed already: is it exactly HEAD plus the patches? Compare with an index holding that.
index=$(mktemp)
trap 'rm -f "$index"' EXIT
cp "$(git -C "$src" rev-parse --absolute-git-dir)/index" "$index"
if GIT_INDEX_FILE=$index git -C "$src" apply --cached "$root"/patches/*.patch &&
   GIT_INDEX_FILE=$index git -C "$src" diff --quiet; then
    echo "Patches already applied."
else
    echo "$src differs from its commit plus patches/. Save what you want to keep in a patch," >&2
    echo "or discard it with: git -C $src checkout ." >&2
    exit 1
fi
