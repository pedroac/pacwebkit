# Stage 2: stage 1 plus the full JavaScript engine (all JIT tiers).
# WebAssembly comes with it: WebKit does not compile with JIT on and WebAssembly off.
include("${CMAKE_CURRENT_LIST_DIR}/1-html.cmake")

pac_set(OFF ENABLE_C_LOOP)
pac_set(ON  ENABLE_JIT ENABLE_DFG_JIT ENABLE_FTL_JIT ENABLE_SAMPLING_PROFILER
            ENABLE_WEBASSEMBLY ENABLE_WEBASSEMBLY_BBQJIT ENABLE_WEBASSEMBLY_OMGJIT)
