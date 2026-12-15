# What the scripts set for the browser they run. Each one can be set in the environment instead.

# GStreamer's GL video sink corrupts H.264 frames on this machine (NVIDIA).
# Set WEBKIT_GST_DISABLE_GL_SINK=0 to try it again.
export WEBKIT_GST_DISABLE_GL_SINK=${WEBKIT_GST_DISABLE_GL_SINK-1}

# Load only the NVIDIA graphics driver: otherwise Mesa and LLVM come along (about
# 13 MB per web process). Set __EGL_VENDOR_LIBRARY_FILENAMES yourself to override.
nvidia_egl=/usr/share/glvnd/egl_vendor.d/10_nvidia.json
if [ -f "$nvidia_egl" ] && [ -e /dev/nvidiactl ]; then
    export __EGL_VENDOR_LIBRARY_FILENAMES=${__EGL_VENDOR_LIBRARY_FILENAMES-$nvidia_egl}
fi

# The engine's own defaults (JIT, size guard, video players, decoder threads) are in the engine
# itself, so that an installed engine needs no setting; see the README for how to change them.

# Runs a browser with a cap on its RAM (all its processes together). Past it, Linux moves
# what was not used lately into swap, compressed RAM (zram) here, and brings it back when
# touched. PAC_RAM_HIGH=0 turns this off, for example if pages stutter.
pac_run_capped() {
    local high=${PAC_RAM_HIGH-1500M}
    if [ "$high" != 0 ] && systemd-run --user --scope -q true 2>/dev/null; then
        exec systemd-run --user --scope -q --expand-environment=no -p MemoryHigh="$high" -- "$@"
    fi
    exec "$@"
}
