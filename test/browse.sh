#!/usr/bin/env bash
# Runs pacweb and records its memory, including live JavaScript, until you close it.
# Usage: test/browse.sh LABEL [address]
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
label=${1:?label required}; shift
if pgrep -x pacweb >/dev/null; then
    echo "Close pacweb first: a running one would take over and nothing would be logged." >&2
    exit 1
fi
mkdir -p "$root/results"
BUILD_ONLY=1 "$root/pacweb.sh"
log=$root/results/$label-gc.log
: > "$log"
PAC_GC_LOG=$log "$root/test/record.py" "$label" > "$root/results/$label-summary.txt" &
PAC_JS_CLEANUP=${PAC_JS_CLEANUP-0} PAC_MEMORY_REPORT=5 JSC_logGC=1 "$root/pacweb.sh" "$@" 2>> "$log" || true
wait
cat "$root/results/$label-summary.txt"
# The last report of the web process that was largest in RAM.
echo
tag=$(grep -a -o '\[pac-memory .*' "$log" | sort -t= -k2 -n | tail -n 1 | cut -d' ' -f2 || true)
[ -n "$tag" ] && grep -a -o "\[pac-memory $tag .*" "$log" | tail -n 1 | tr ' ' '\n'
# What each forced JavaScript cleanup gained, if asked for with PAC_JS_CLEANUP=seconds.
grep -a -o '\[pac-cleanup\] .*' "$log" || true
grep -a -o 'pacwebkit: a web process passed [0-9]* MB and was ended' "$log" || true
