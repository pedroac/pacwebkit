# Stage 3: stage 2 plus video and audio playback (for YouTube).
# Camera/microphone, WebRTC, WebCodecs and DRM (encrypted media) stay off.
include("${CMAKE_CURRENT_LIST_DIR}/2-js.cmake")

pac_set(ON USE_GSTREAMER USE_GSTREAMER_GL ENABLE_VIDEO ENABLE_WEB_AUDIO ENABLE_MEDIA_SOURCE
           ENABLE_MEDIA_SESSION ENABLE_MEDIA_CONTROLS_CONTEXT_MENUS
           ENABLE_VIDEO_USES_ELEMENT_FULLSCREEN)
