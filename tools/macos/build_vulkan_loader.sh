#!/bin/bash
# The Vulkan loader the macOS app ships in Contents/Frameworks, beside MoltenVK: the Khronos loader of one pinned Vulkan
# SDK release, built for the app's minimum macOS. Homebrew's is built for the machine it came from and has Homebrew's
# folders in it; this one looks only in the app (Contents/Resources/vulkan/icd.d) and the system's places.
#
#   tools/macos/build_vulkan_loader.sh [out]       out: where libvulkan.1.dylib goes (default out/vulkan-macos)
#
# The sources are downloaded once into out/vulkan-macos/work (VK_SRC=<folder> takes the two .tar.gz from there) and
# checked against their SHA-256. Needs cmake and ninja (brew install cmake ninja). A minute or two.
set -euo pipefail
cd "$(dirname "$0")/../.."
VK=1.4.363.0
HEADERS_SHA=4a078be12bef21cfebc09d878b77a63cff9d68f899254a0b00d0e37ef73e7f7e
LOADER_SHA=941eff558fc74f248745fb7df367640cf89a8457f216dae498a74ae14b6ba6f7
MACOS_MIN=${MACOS_MIN:-14.0}  # as the macos preset's CMAKE_OSX_DEPLOYMENT_TARGET
OUT=${1:-out/vulkan-macos}
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)
W=$OUT/work
mkdir -p "$W"

fetch() {  # repository sha256 file
    if [ ! -f "$W/$3" ]; then
        if [ -n "${VK_SRC:-}" ] && [ -f "$VK_SRC/$3" ]; then cp "$VK_SRC/$3" "$W/$3"
        else curl -fL --retry 3 -o "$W/$3.part" "https://github.com/KhronosGroup/$1/archive/refs/tags/vulkan-sdk-$VK.tar.gz"
             mv "$W/$3.part" "$W/$3"; fi
    fi
    echo "$2  $W/$3" | shasum -a 256 -c --quiet || { echo "$W/$3: wrong SHA-256"; exit 1; }
}
unpack() { rm -rf "$W/$2" && mkdir -p "$W/$2" && tar -xf "$W/$1" -C "$W/$2" --strip-components 1; }

fetch Vulkan-Headers $HEADERS_SHA Vulkan-Headers-$VK.tar.gz
fetch Vulkan-Loader $LOADER_SHA Vulkan-Loader-$VK.tar.gz
P=$W/prefix
CM=(-G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$P" -DCMAKE_PREFIX_PATH="$P"
    -DCMAKE_C_COMPILER=/usr/bin/clang -DCMAKE_CXX_COMPILER=/usr/bin/clang++
    -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOS_MIN" -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_INSTALL_NAME_DIR=@rpath)
unpack Vulkan-Headers-$VK.tar.gz headers
cmake -S "$W/headers" -B "$W/headers/build" "${CM[@]}" >"$W/headers.log" && cmake --install "$W/headers/build" >>"$W/headers.log"
unpack Vulkan-Loader-$VK.tar.gz loader
# SYSCONFDIR: its own system search folder, which would otherwise be this build's prefix, a path under the builder's
# home inside the shipped library
cmake -S "$W/loader" -B "$W/loader/build" "${CM[@]}" -DBUILD_TESTS=OFF -DSYSCONFDIR=/etc >"$W/loader.log"
cmake --build "$W/loader/build" >>"$W/loader.log" && cmake --install "$W/loader/build" >>"$W/loader.log"

cp -L "$P/lib/libvulkan.1.dylib" "$OUT/libvulkan.1.dylib"
chmod u+w "$OUT/libvulkan.1.dylib"
install_name_tool -id @rpath/libvulkan.1.dylib "$OUT/libvulkan.1.dylib" 2>/dev/null
codesign -f -s - "$OUT/libvulkan.1.dylib" 2>/dev/null
cp "$W/loader/LICENSE.txt" "$OUT/Vulkan-Loader-LICENSE.txt"
f=$OUT/libvulkan.1.dylib
minos=$(otool -l "$f" | awk '/LC_BUILD_VERSION/ {b=1} b && /minos/ {print $2; exit}')
if strings -a "$f" | grep -q -e "$HOME" -e /opt/homebrew; then echo "$f names this machine's folders"; exit 1; fi
echo "$f: Vulkan-Loader $VK, macOS $minos+, $(du -h "$f" | cut -f1)"
