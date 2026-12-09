# Stage 4 optimized for size: same features, -Os instead of -O3, and the linker
# merges identical functions where that is safe. That needs lld: without developer
# mode WebKit links with GNU ld, which has no --icf.
include("${CMAKE_CURRENT_LIST_DIR}/4-games.cmake")

foreach (lang C CXX)
    set(CMAKE_${lang}_FLAGS_RELEASE "-Os -DNDEBUG" CACHE STRING "pacwebkit" FORCE)
endforeach ()
foreach (kind EXE SHARED MODULE)
    set(CMAKE_${kind}_LINKER_FLAGS_RELEASE "-fuse-ld=lld -Wl,--icf=safe" CACHE STRING "pacwebkit" FORCE)
endforeach ()
