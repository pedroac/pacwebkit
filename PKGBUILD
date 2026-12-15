# Maintainer: Pedro Amaral Couto
# WPE WebKit with this repository's patches, as a replacement for the system's wpewebkit.
#   git submodule update --init --depth 1 && makepkg -si
# The engine is built from the checkout (webkit/ with patches/ applied), not downloaded.
pkgname=wpewebkit-pac
pkgver=2.55.1
pkgrel=3
pkgdesc='WPE WebKit with pacwebkit patches: tuned to use less RAM, with bug fixes (video that survives a seek)'
arch=(x86_64)
license=(LGPL-2.1-or-later BSD-2-Clause)
# What wpewebkit depends on; pacweb and other WPE programs then run on this engine without any setting.
depends=(at-spi2-core atk bubblewrap cairo enchant expat fontconfig freetype2 glib2 glibc gst-plugins-bad-libs gst-plugins-base-libs
         gstreamer harfbuzz harfbuzz-icu hyphen icu lcms2 libatomic libavif libdrm libepoxy libgcc libgcrypt libinput libjpeg-turbo
         libjxl libpng libseccomp libsoup3 libstdc++ libsystemd libtasn1 libwebp libxkbcommon libxml2 libxslt mesa openjpeg2 sqlite
         ttf-font wayland woff2 xdg-dbus-proxy zlib)
makedepends=(clang cmake ninja ccache gperf ruby unifdef python git)
provides=("wpewebkit=$pkgver" libWPEWebKit-2.0.so=1-64)
conflicts=(wpewebkit)
options=(!debug !lto)

build() {
    # 4 jobs: a compile can need 1.5 GB; JOBS=n changes it. A clean build takes about 50 minutes.
    make -C "$startdir" engine PREFIX=/usr BUILD="$srcdir/build" JOBS="${JOBS:-4}"
}

package() {
    make -C "$startdir" install PREFIX=/usr BUILD="$srcdir/build" DESTDIR="$pkgdir"
    rm -f "$pkgdir/usr/share/pacwebkit-files" # pacman keeps the list of files
}
