# Draft for WebKit Bugzilla (not filed): YouTube stops after a seek with avdec_h264 and two threads

Review before filing. What was seen is written as seen; what is believed is marked.

**Component:** WebKit WPE / Platform GStreamer (MSE). **Version:** WPE WebKit 2.54.4 (Arch Linux), also a trunk build at a20547095caa.
GStreamer 1.28.9, gst-libav with `avdec_h264`. NVIDIA GTX 1660 SUPER (its NVDEC decoders cannot load inside the sandbox, so libav is used).

## Steps

1. Open `https://www.youtube.com/watch?v=jlwtj6RWu5w`, let it play.
2. Click on the time bar to move ahead.

## Seen

The video stops showing frames and the page says "An error occurred." Epiphany (WebKitGTK) did the same on this computer. With
`GST_DEBUG=2` the first error is:

```
WARN libav gstavviddec.c:1265:gst_ffmpegviddec_get_buffer2:<avdec_h264-0> Couldn't get codec frame !
ERROR libav :0:: get_buffer() failed
ERROR libav :0:: thread_get_buffer() failed
ERROR libav :0:: no frame!
WARN videodecoder gstvideodecoder.c:4864:_gst_video_decoder_error:<avdec_h264-0> error: Failed to send data for decoding
WARN videodecoder gstvideodecoder.c:4866:_gst_video_decoder_error:<avdec_h264-0> error: Invalid input packet
WARN webkitmsesrc WebKitMediaSourceGStreamer.cpp:622:webKitMediaSrcLoop:<webkitmediasrc2> error: Failed to push buffer
ERROR webkitmediaplayer MediaPlayerPrivateGStreamer.cpp:2210:handleMessage: Failed to send data for decoding (code=7)
```

It happened about 32 s into the log, which is when the seek was made.

## Changing one thing

`MediaPlayerPrivateGStreamer::configureVideoDecoder` sets `max-threads` to 2 on the avdec decoders. With 1, seeking works (the same
page, many seeks). Nothing else was changed. Disabling `avdec_h264` only moved the failure (WebKit still offers H.264 because of
`nvh264dec`, which cannot load, so nothing decodes).

## Believed, not shown

With frame threading the decoder asks for output frames from several threads, and a flush from the seek makes `gst_video_decoder_allocate_output_frame`
fail ("Couldn't get codec frame"). The cause may be in gst-libav or GStreamer's video decoder base class, not in WebKit.

## Related

- https://bugs.webkit.org/show_bug.cgi?id=270622 and https://bugs.webkit.org/show_bug.cgi?id=293239 (decoder latency with several threads; max-threads=2 was the mitigation there).
  Not a duplicate as far as the titles say; to be read in full before filing.

## The workaround used here (not a proposal)

`patches/0004-video-decoder-fixes.patch`: one thread unless `PAC_VIDEO_DECODER_THREADS` says otherwise. That costs decoding speed on large
videos, so as it stands it is not a change WebKit could take; a fix would be where the allocation fails. To find: whether the seek can be made
to wait for the decoder's flush (a test with `gst-launch` and a seeking MSE source), and whether gst-libav has a bug for it.
