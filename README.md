# pacwebkit

A leaner build of WebKit's WPE port, tuned to use less RAM. It is meant for the pacweb
browser and still has to run Gmail, YouTube, Facebook and itch.io.

## Build and run

WebKit is a submodule in `webkit/`, pinned to commit `a20547095caa` (2026-12-07), and our
changes to it are kept as patches in `patches/` (`WEBKIT_SRC` uses other sources instead).

```sh
git submodule update --init --depth 1   # fetch WebKit (large)
./apply-patches.sh                      # build.sh also does this on untouched sources
./build.sh 4-games                      # a clean build takes about 50 minutes
./pacweb.sh https://www.youtube.com/    # builds a copy of pacweb against it and runs it
./run.sh 4-games https://example.org/   # or WebKit's MiniBrowser
```

## Install

The engine replaces the system's WPE WebKit: it is installed as WebKit is, with the same
file names, and every program that uses WPE (pacweb first) runs on it. Nothing has to be
set or started in a special way; the changes are the engine's own defaults (see Settings).

On Arch, as a package that takes the place of `wpewebkit` (pacman keeps track of it):

```sh
git submodule update --init --depth 1
makepkg -si          # builds the engine (about 50 minutes) and installs wpewebkit-pac, replacing wpewebkit
```

Anywhere else, `make` and `sudo make install` do the same into a prefix:

```sh
make PREFIX=/usr/local    # the engine only (the prefix is compiled into it)
sudo make install PREFIX=/usr/local
sudo make uninstall PREFIX=/usr/local
```

`PREFIX` (default `/usr/local`; then `ldconfig` must look in `/usr/local/lib`), `DESTDIR`, `STAGE` and `JOBS`
can be set. A build has its own folder for each prefix (`build/make-4-games-usr-local`, another 5 GB and a full build the first time). Programs
built against the old WebKit keep working: the library keeps its name. A running browser has to be restarted.

## Development

`JOBS` sets the parallel compile jobs (default 4). On a 7.5 GB machine, 6 ran out of memory
and took desktop services down with them.

`pacweb.sh` reads pacweb from `~/Projects/pac/pacweb` (`PACWEB` to change it) and leaves
that folder untouched. pacweb runs once: close it completely before changing a setting.

## Stages

| Stage | Adds |
|---|---|
| `1-html` | HTML and CSS; JavaScript interpreter only, off by default |
| `2-js` | JavaScript with JIT and WebAssembly |
| `3-media` | video, audio, Media Source (GStreamer) |
| `4-games` | WebGL and gamepads: the one to use |
| `4-games-small` | the same built with `-Os`: smaller library, slower, saves only 4-12 MB of RAM |

## Settings

Environment variables. The defaults below are the engine's own (set in its code), except where a script is named; an
environment variable changes them. Figures are from one machine (NVIDIA, zram swap) and are approximate.

| Variable | Default | What it does |
|---|---|---|
| `PAC_LIMIT` | 600 | MB; a web process frees what it can from a third of this, harder from half. `pacweb.sh` only. About 150 MB less on a YouTube page. 2048 is pacweb's own value. |
| `PAC_RAM_HIGH` | 1500M | Cap on RAM for all of pacweb; Linux moves unused memory to swap. `pacweb.sh` only. 0 turns it off. |
| `PAC_WEB_KILL_MB` | 2500 | A web process passing this (swap included) is ended; Ctrl+R reloads. 0 turns it off. |
| `PAC_JIT_MIN_AVAILABLE` | 1500 | A web process started with less than this many MB available runs without the JIT (about a third less on YouTube; Facebook comments then lag and leave a gap). `JSC_useJIT=0` or `1` forces it. |
| `PAC_RELEASE_VIDEO_AFTER` | 3 | Seconds out of view after which a streamed video gives up its player. About 15 MB each; roughly 0.5 GB on a long Facebook scroll. 0 turns it off. |
| `PAC_VIDEO_DECODER_THREADS` | 1 | With 2 (WebKit's value), H.264 video often broke after a seek. |
| `PAC_VIDEO_DRAIN` | 0 | 1 restores WebKit's emptying of the decoder when data runs short, which showed as grey blocks. |
| `WEBKIT_GST_DISABLE_GL_SINK` | 1 | H.264 frames were corrupted with GStreamer's GL sink here. pacweb sets it on NVIDIA; `settings.sh` for the scripts. |
| `__EGL_VENDOR_LIBRARY_FILENAMES` | NVIDIA's | Keeps Mesa and LLVM out: about 13 MB per web process. Set only on NVIDIA, by pacweb and by `settings.sh`. |
| `PAC_CACHE_MODEL` | document-browser | `run.sh` only: cache less in memory, keep the disk cache. |
| `PAC_MEMORY_REPORT` | off | Seconds between lines on stderr counting what each web process holds. |
| `PAC_JS_CLEANUP` | off | Seconds between forced JavaScript cleanups. A measurement tool: on Facebook it gained 0-80 MB and froze the page for 0.1-0.2 s. |

## Patches

| Patch | Contents |
|---|---|
| `0001` | build with video disabled (stages 1 and 2) |
| `0002` | MiniBrowser cache model |
| `0003` | JIT by available memory |
| `0004` | video fixes: decoder threads, no draining |
| `0005` | release of off-screen video players |
| `0006` | memory report and size guard (needs `0005`) |

After changing WebKit, write the change back to its patch, naming the files it covers:

```sh
git -C webkit diff Source/WebKit/UIProcess/Launcher/glib/ProcessLauncherGLib.cpp \
    > patches/0003-jit-by-available-memory.patch
./apply-patches.sh      # "already applied" means patches/ and webkit/ agree
```

The submodule always shows as modified in `git status`: that is the applied patches. Do not
commit inside it.

## Measuring

`test/browse.sh LABEL [address]` runs pacweb, records memory until you close it and prints a
summary, with what the largest web process says it holds. Recordings go to `results/`.

| Script | Measures |
|---|---|
| `test/smoke.sh STAGE [URL]` | headless snapshot; run once before `memory.py` |
| `test/memory.py` | web-process memory under different settings |
| `test/scroll.py` | a self-scrolling page of pictures; run once before `js.py` |
| `test/js.py` | memory and live JavaScript under different settings |
| `test/record.py` | a running pacweb, by kind of memory |

`test/videos.html` (the cost of videos) and `test/video-release.html` (do they still behave
after release) are served over HTTP beside a `clip.mp4`. Make the test files with:

```sh
mkdir -p build/images build/videos
ffmpeg -f lavfi -i testsrc2=size=1280x720:rate=7 -frames:v 300 -q:v 5 -start_number 0 build/images/%d.jpg
ffmpeg -f lavfi -i testsrc2=size=720x1280:rate=30 -f lavfi -i sine -t 10 -c:v libx264 -pix_fmt yuv420p \
    -profile:v high -level 3.1 -b:v 2M -g 60 -c:a aac \
    -movflags +frag_keyframe+empty_moov+default_base_moof build/videos/clip.mp4
cp test/videos.html test/video-release.html build/videos/
python3 -m http.server 8767 --bind 127.0.0.1 --directory build/videos
```

## What was found

- WebKit already drops decoded pictures that are off screen.
- Its own allocator is better than the system's here: about 85 MB less on YouTube.
- On Facebook, memory grows with scrolling. Videos were the largest part that could be given
  back; JavaScript data is now the largest part.

## Still open

- No check for telemetry yet.
- NVIDIA's hardware H.264 decoder fails to load, so video is decoded in software.
