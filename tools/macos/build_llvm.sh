#!/bin/bash
# The compiler the macOS app ships in Contents/Resources/compiler, which builds the game code on the player's Mac
# (sdk/runtime/app/game_code.cpp): clang and ld64.lld from a pinned LLVM release, built here for the app's minimum macOS.
# Homebrew's are built for the machine they came from and load 230 MB of LLVM libraries; these are self-contained (only
# the system's libc++ and libSystem), compile and link for arm64 only, and need no Xcode tools on the player's Mac.
#
#   tools/macos/build_llvm.sh [out]       out: where clang and ld64.lld go (default out/llvm-macos)
#
# Downloads the source once into out/llvm-macos/src (LLVM_SRC=<.tar.xz> uses a copy you have), checks its SHA-256,
# builds with the Xcode command line tools' clang, cmake and ninja (brew install cmake ninja). About 30-60 minutes on
# an M-series Mac; an existing build folder makes later runs incremental.
set -euo pipefail
cd "$(dirname "$0")/../.."
VERSION=23.1.7
SHA256=dad1251bcc0b96000c6dc68097b571b7de9794cb77c30c0adbd35d297de6923c
MACOS_MIN=${MACOS_MIN:-14.0}  # as the macos preset's CMAKE_OSX_DEPLOYMENT_TARGET
OUT=${1:-out/llvm-macos}
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)
WORK=$OUT/work
mkdir -p "$WORK"

archive=${LLVM_SRC:-$WORK/llvm-project-$VERSION.src.tar.xz}
if [ ! -f "$archive" ]; then
    curl -fL --retry 3 -o "$archive.part" \
        "https://github.com/llvm/llvm-project/releases/download/llvmorg-$VERSION/llvm-project-$VERSION.src.tar.xz"
    mv "$archive.part" "$archive"
fi
echo "$SHA256  $archive" | shasum -a 256 -c - >/dev/null || { echo "$archive: wrong SHA-256"; exit 1; }

src=$WORK/llvm-project-$VERSION.src
if [ ! -d "$src/llvm" ]; then
    rm -rf "$src.part" && mkdir "$src.part"
    tar -xf "$archive" -C "$src.part" --strip-components 1 llvm-project-$VERSION.src/llvm \
        llvm-project-$VERSION.src/clang llvm-project-$VERSION.src/lld llvm-project-$VERSION.src/cmake \
        llvm-project-$VERSION.src/third-party llvm-project-$VERSION.src/libunwind \
        llvm-project-$VERSION.src/libc  # (LLVM's Support uses libc's shared headers)
    mv "$src.part" "$src"
fi

# no optional libraries (zlib, zstd, libxml2, terminfo, libedit): nothing to find on the player's Mac
cmake -G Ninja -S "$src/llvm" -B "$WORK/build" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_C_COMPILER=/usr/bin/clang -DCMAKE_CXX_COMPILER=/usr/bin/clang++ \
    -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOS_MIN" \
    -DLLVM_ENABLE_PROJECTS="clang;lld" -DLLVM_TARGETS_TO_BUILD=AArch64 \
    -DLLVM_ENABLE_ASSERTIONS=OFF -DLLVM_BUILD_LLVM_DYLIB=OFF -DLLVM_LINK_LLVM_DYLIB=OFF \
    -DLLVM_ENABLE_ZLIB=OFF -DLLVM_ENABLE_ZSTD=OFF -DLLVM_ENABLE_LIBXML2=OFF -DLLVM_ENABLE_TERMINFO=OFF \
    -DLLVM_ENABLE_LIBEDIT=OFF -DLLVM_ENABLE_LIBPFM=OFF -DLLVM_ENABLE_Z3_SOLVER=OFF -DLLVM_ENABLE_CURL=OFF \
    -DLLVM_ENABLE_HTTPLIB=OFF -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF -DLLVM_INCLUDE_BENCHMARKS=OFF \
    -DLLVM_INCLUDE_DOCS=OFF -DLLVM_INCLUDE_UTILS=OFF -DLLVM_BUILD_TOOLS=OFF \
    -DCLANG_ENABLE_ARCMT=OFF -DCLANG_ENABLE_STATIC_ANALYZER=OFF -DCLANG_PLUGIN_SUPPORT=OFF \
    -DCLANG_INCLUDE_TESTS=OFF -DCLANG_INCLUDE_DOCS=OFF -DCLANG_BUILD_TOOLS=ON -DLLD_BUILD_TOOLS=ON \
    -DLLVM_ENABLE_BINDINGS=OFF -DLLVM_ENABLE_OCAMLDOC=OFF -DLLVM_APPEND_VC_REV=OFF \
    >"$WORK/configure.log"
ninja -C "$WORK/build" clang lld

# lld picks its flavour from its name; the build machine's paths stay out of the shipped files (no debug info)
cp "$WORK/build/bin/clang-${VERSION%%.*}" "$OUT/clang"
cp "$WORK/build/bin/lld" "$OUT/ld64.lld"
strip -x "$OUT/clang" "$OUT/ld64.lld"
codesign -f -s - "$OUT/clang" "$OUT/ld64.lld" 2>/dev/null
cp "$src/llvm/LICENSE.TXT" "$OUT/LLVM-LICENSE.txt"

for f in "$OUT/clang" "$OUT/ld64.lld"; do
    minos=$(otool -l "$f" | awk '/LC_BUILD_VERSION/ {b=1} b && /minos/ {print $2; exit}')
    deps=$(otool -L "$f" | tail -n +2 | awk '{print $1}' | grep -v -e '^/usr/lib/' -e '^/System/' || true)
    [ -z "$deps" ] || { echo "$f loads $deps"; exit 1; }
    echo "$f: macOS $minos+, $(du -h "$f" | cut -f1)"
done
