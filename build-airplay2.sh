#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
docker run --rm --platform linux/arm64 -v "$ROOT:/work" -w /work alpine:3.22 sh -eu -c '
 apk add --no-cache build-base linux-headers libusb-dev soxr-dev avahi-dev openssl-dev libconfig-dev popt-dev autoconf automake libtool git pkgconf libplist-dev libplist-util libsodium-dev libgcrypt-dev util-linux-dev xxd
 work=/work/build/airplay2
 out="$work/dist"
 mkdir -p "$work"
 fetch() {
   if [ ! -d "$work/$1/.git" ]; then
     git -c advice.detachedHead=false clone --depth 1 --branch "$3" "$2" "$work/$1"
   fi
   [ "$(git -C "$work/$1" rev-parse HEAD)" = "$4" ] || {
     echo "Unexpected source revision in $work/$1" >&2
     exit 1
   }
 }
 fetch shairport-sync https://github.com/mikebrady/shairport-sync.git 5.6.3 7ce90d89529dd760488f20592a7cbff626672f6c
 fetch nqptp https://github.com/mikebrady/nqptp.git 1.2.9 ab8fb67483411640fd7f1e193889482f2421c37c
 fetch ffmpeg https://github.com/FFmpeg/FFmpeg.git n7.1.5 3a0867c2bfda4a4d4309ca1a8cbdc6175e67f587

 cd "$work/ffmpeg"
 ./configure --prefix=/opt/ffmpeg --disable-static --enable-shared --disable-programs \
   --disable-everything --disable-autodetect --disable-doc --disable-network \
   --disable-avdevice --disable-avfilter --disable-swscale --enable-small \
   --enable-decoder=aac,alac
 make -j4
 make install
 export PKG_CONFIG_PATH=/opt/ffmpeg/lib/pkgconfig
 export LD_LIBRARY_PATH=/opt/ffmpeg/lib

 cd "$work/nqptp"
 autoreconf -fi
 ./configure
 make -j4

 cd "$work/shairport-sync"
 autoreconf -fi
 ./configure --with-os=linux --with-stdout --with-ssl=openssl --with-soxr \
   --with-avahi --with-airplay-2 --sysconfdir=/opt/airplay-usb2
 make -j4

 cd /work
 mkdir -p "$out/lib"
 cc -O2 -pthread -std=gnu99 -Isrc/libmaru src/libmaru/libmaru.c src/libmaru/fifo.c src/player.c -lusb-1.0 -lsoxr -lm -o "$out/maru-player"
 cp "$work/shairport-sync/shairport-sync" "$work/nqptp/nqptp" "$out/"
 cp openwrt/run.sh "$out/"
 cp openwrt/airplay2.conf "$out/airplay.conf"
 cp openwrt/airplay-usb2.init "$out/"
 chmod 755 "$out/run.sh" "$out/airplay-usb2.init"

 for binary in shairport-sync nqptp maru-player; do
   ldd "$out/$binary" > "$work/$binary.ldd"
   while read -r soname arrow library rest; do
     case "$soname" in
       libc.musl-*|libavahi-client.so.*|libavahi-common.so.*|libdbus-1.so.*|libexpat.so.*) continue ;;
     esac
     if [ "$arrow" = "=>" ]; then
       cp -L "$library" "$out/lib/$soname"
     fi
   done < "$work/$binary.ldd"
 done
 export LD_LIBRARY_PATH="$out/lib"
 "$out/shairport-sync" -V | grep -E "^5\.6\.3.*AirPlay2.*smi11"
 "$out/nqptp" -V | grep -E "1\.2\.9.*smi11"
 cd "$out"
 sha256sum airplay.conf airplay-usb2.init run.sh maru-player nqptp shairport-sync lib/* > SHA256SUMS
'
