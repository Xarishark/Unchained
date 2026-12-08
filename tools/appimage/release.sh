#!/bin/sh
# The Linux release, as release.bat is Windows': the game built in an Ubuntu 22.04 container (linux-portable), then
# packed with LLVM's own clang and lld into one AppImage.
#
#   tools/appimage/release.sh <image> <LLVM release dir> <runtime> [out.AppImage]
#
# <image> is a podman image of Ubuntu 22.04 with clang, lld, cmake 3.28+, ninja, python3 and SDL3's build libraries
# (X11, Wayland, PipeWire, PulseAudio, ALSA, libdecor, udev, dbus, ibus); <LLVM release dir> an unpacked
# LLVM-<version>-Linux-X64 (github.com/llvm/llvm-project/releases); <runtime> the AppImage type 2 runtime. The game
# files are read through assets/ as for any build, and nothing of them goes into the image. Without assets/default.xbe
# the executable is built from metadata/game instead (XBE_FROM_METADATA, as build.bat does), with no game files at all.
set -e
image=$1
llvm=$(cd "$2" && pwd)
runtime=$(cd "$(dirname "$3")" && pwd)/$(basename "$3")
src=$(cd "$(dirname "$0")/../.." && pwd)
# the version every screen shows (src/common/version.h), in the file's name as the Windows release has it
version=$(sed -n 's/.*kUnchainedVersion = "\([^"]*\)".*/\1/p' "$src/src/common/version.h")
out=${4:-Unchained-$version-Linux-x86_64.AppImage}
# the source at /src, the game files where assets/ points (read only), or none: the metadata
mounts=
from_metadata=OFF
if [ -f "$src/assets/default.xbe" ]; then
    assets=$(readlink -f "$src/assets")
    mounts="-v $assets:$assets:ro"
elif [ -f "$src/metadata/game/xbe.sha1" ]; then
    from_metadata=ON
    echo "No assets/default.xbe: building the executable from metadata/game, without the game."
else
    echo "Put the game's files in assets/ (or check out metadata/game) first." >&2
    exit 1
fi
# shellcheck disable=SC2086
podman run --rm --userns=keep-id -v "$src:/src" $mounts -w /src "$image" \
    sh -c "cmake --preset linux-portable -DXBE_FROM_METADATA=$from_metadata && cmake --build out/build/linux-portable"
VERSION=$version LLVM_DIR=$llvm sh "$src/tools/appimage/build_appimage.sh" "$src/out/build/linux-portable" "$runtime" "$out"
