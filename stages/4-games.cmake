# Stage 4: stage 3 plus WebGL and gamepads (for games on itch.io).
# WebAssembly and Web Audio are already on from stages 2 and 3. WebXR stays off.
include("${CMAKE_CURRENT_LIST_DIR}/3-media.cmake")

pac_set(ON ENABLE_WEBGL ENABLE_GAMEPAD)
