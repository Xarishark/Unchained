#!/bin/bash
# Unchained's macOS release (Apple Silicon, macOS 14+):
#
#   tools/macos/package.sh [version]        version: src/common/version.h's when left out
#
# Writes out/release/unchained-<version>-macos-arm64.zip (Unchained.app at the top, recomplauncher.json beside it),
# SHA256SUMS-macos.txt and BUILDINFO-macos.json. Like the Windows zip and the AppImage the app holds no game code:
# the player's xbe is recompiled and built into the game library on their Mac (sdk/runtime/app/game_code.cpp) with
# the compiler packed here. The executable is built from metadata/game (XBE_FROM_METADATA), so no copy of the game
# is needed; an audit fails the build if anything of the game or a personal path gets in.
#
# Needs the Xcode command line tools, cmake, ninja and Homebrew's molten-vk (built for macOS 12+, shipped as it is).
# The compiler (tools/macos/build_llvm.sh) and the Vulkan loader (tools/macos/build_vulkan_loader.sh) are built here
# first if out/llvm-macos and out/vulkan-macos lack them. Ad-hoc signed: players open it once with Control-click >
# Open, or System Settings > Privacy & Security > Open Anyway. A public release could be signed with a Developer ID
# and notarized; it would then need com.apple.security.cs.disable-library-validation to load the game library.
set -euo pipefail
cd "$(dirname "$0")/../.."
root=$PWD
version=${1:-$(sed -n 's/.*kUnchainedVersion = "\(.*\)";/\1/p' src/common/version.h)}
min_macos=14.0
name=unchained-$version-macos-arm64
build=$root/out/build/macos-package
out=$root/out/release
stage=$out/$name
app=$stage/Unchained.app
contents=$app/Contents
res=$contents/Resources
mvk=${MOLTENVK:-/opt/homebrew/opt/molten-vk}

[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || { echo "build on an Apple Silicon Mac" >&2; exit 1; }
[[ -f "$mvk/lib/libMoltenVK.dylib" ]] || { echo "no $mvk/lib/libMoltenVK.dylib (brew install molten-vk)" >&2; exit 1; }
[[ -x out/llvm-macos/clang && -x out/llvm-macos/ld64.lld ]] || tools/macos/build_llvm.sh out/llvm-macos
[[ -f out/vulkan-macos/libvulkan.1.dylib ]] || tools/macos/build_vulkan_loader.sh out/vulkan-macos

# ---- the executable, the recompiler and the compiler folder -----------------------------------------------------
# Source paths mapped to "." so no local path ends up in a binary (through add_compile_options, which quotes it: the
# checkout's path may have spaces).
mkdir -p "$build"
printf 'add_compile_options("-ffile-prefix-map=%s=.")\n' "$root" >"$build/prefix-map.cmake"
cmake --preset macos-release -B "$build" -DCMAKE_PROJECT_INCLUDE="$build/prefix-map.cmake" -DXBE_FROM_METADATA=ON \
      -DXBE_MACOS_LLVM="$root/out/llvm-macos" -DCMAKE_IGNORE_PREFIX_PATH=/opt/homebrew >"$build/configure.log"
cmake --build "$build" --target Unchained compiler_files xbe_recomp

# Everything a Mach-O inside links must be in the system or in the bundle.
check_links() {
    local bad
    bad=$(otool -L "$1" | tail -n +2 | awk '{print $1}' |
          grep -vE '^(/usr/lib/|/System/Library/|@rpath/(libvulkan\.1|libMoltenVK)\.dylib$)' || true)
    [[ -z "$bad" ]] || { echo "$1 links outside the system and the bundle:" >&2; echo "$bad" >&2; exit 1; }
}

# ---- Unchained.app ------------------------------------------------------------------------------------------------
rm -rf "$stage"
mkdir -p "$contents/MacOS" "$contents/Frameworks" "$res/vulkan/icd.d" "$res/licenses"
install -m755 "$build/Unchained" "$contents/MacOS/Unchained"
# -x: local symbols only. The game library binds to the executable's exported functions when it is loaded.
strip -x "$contents/MacOS/Unchained"
for r in $(otool -l "$contents/MacOS/Unchained" | awk '/LC_RPATH/ {getline; getline; print $2}'); do
    install_name_tool -delete_rpath "$r" "$contents/MacOS/Unchained"
done
install_name_tool -add_rpath @executable_path/../Frameworks "$contents/MacOS/Unchained"
check_links "$contents/MacOS/Unchained"

# Vulkan: the Khronos loader (app::VulkanLoader opens it from Contents/Frameworks) and MoltenVK, the driver it finds
# through the manifest in Contents/Resources/vulkan/icd.d, where the macOS loader looks first.
cp out/vulkan-macos/libvulkan.1.dylib "$contents/Frameworks/"
cp -L "$mvk/lib/libMoltenVK.dylib" "$contents/Frameworks/"
chmod u+w "$contents/Frameworks"/*.dylib
install_name_tool -id @rpath/libMoltenVK.dylib "$contents/Frameworks/libMoltenVK.dylib" 2>/dev/null
cat >"$res/vulkan/icd.d/MoltenVK_icd.json" <<'EOF'
{
    "file_format_version": "1.0.0",
    "ICD": {
        "library_path": "../../../Frameworks/libMoltenVK.dylib",
        "api_version": "1.4.0",
        "is_portability_driver": true
    }
}
EOF
for f in "$contents/Frameworks"/*.dylib; do check_links "$f"; done

# The compiler folder without what a build leaves in it: xbe_recomp, the configs and XDK layouts, the headers the game
# code includes, clang and ld64.lld
mkdir -p "$res/compiler"
(cd "$build/compiler" && tar cf - --exclude=./work --exclude=./build.lock --exclude='./*.tmp' .) | (cd "$res/compiler" && tar xf -)
strip -x "$res/compiler/xbe_recomp"
for t in xbe_recomp clang ld64.lld; do
    [[ -x "$res/compiler/$t" ]] || { echo "the compiler folder has no $t" >&2; exit 1; }
    check_links "$res/compiler/$t"
done

cp -R fonts "$res/fonts"
cp res/splash.png "$res/"
cp recomplauncher.json "$res/"
cp README.md "$res/README.md"
cp LICENSE "$res/licenses/Unchained-LICENSE.txt"
cp sdk/THIRD_PARTY.txt "$res/licenses/THIRD_PARTY.txt"
cp "$mvk/LICENSE" "$res/licenses/MoltenVK-LICENSE.txt"
cp out/vulkan-macos/Vulkan-Loader-LICENSE.txt "$res/licenses/"
cp out/llvm-macos/LLVM-LICENSE.txt "$res/licenses/"

# The icon, from Linux's 256 pixel one (tools/installer/art.py draws it)
iconset=$build/Unchained.iconset
rm -rf "$iconset"; mkdir -p "$iconset"
for s in 16 32 64 128 256; do
    sips -z $s $s tools/appimage/unchained.png --out "$iconset/icon_${s}x${s}.png" >/dev/null
done
for s in 16 32 128; do cp "$iconset/icon_$((s * 2))x$((s * 2)).png" "$iconset/icon_${s}x${s}@2x.png"; done
rm "$iconset/icon_64x64.png"
iconutil -c icns "$iconset" -o "$res/Unchained.icns"
cp tools/appimage/unchained.png "$res/unchained.png"

# CFBundleShortVersionString takes digits and dots only
plist_version=$(echo "$version" | sed -E 's/[^0-9.].*$//')
cat >"$contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Unchained</string>
    <key>CFBundleDisplayName</key><string>Unchained</string>
    <key>CFBundleIdentifier</key><string>io.github.devall96.unchained</string>
    <key>CFBundleExecutable</key><string>Unchained</string>
    <key>CFBundleIconFile</key><string>Unchained</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$plist_version</string>
    <key>CFBundleVersion</key><string>$plist_version</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>LSMinimumSystemVersion</key><string>$min_macos</string>
    <key>LSArchitecturePriority</key><array><string>arm64</string></array>
    <key>LSApplicationCategoryType</key><string>public.app-category.action-games</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>GCSupportsControllerUserInteraction</key><true/>
    <key>NSHumanReadableCopyright</key><string>Fan-made port. Not affiliated with the makers of Whiplash.</string>
</dict>
</plist>
PLIST
plutil -lint "$contents/Info.plist" >/dev/null
printf 'APPL????' >"$contents/PkgInfo"

# ---- checks ---------------------------------------------------------------------------------------------------------
# every Mach-O inside: built for the minimum macOS or older
machos() { find "$app" -type f | while read -r f; do file -b "$f" | grep -q Mach-O && echo "$f"; done; }
newer() { [[ "$1" != "$2" && "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -1)" == "$1" ]]; }
while read -r f; do
    m=$(otool -l "$f" | awk '/LC_BUILD_VERSION/ {b=1} b && /minos/ {print $2; exit}')
    [[ -n "$m" ]] && newer "$m" "$min_macos" && { echo "${f#$stage/} is built for macOS $m" >&2; exit 1; }
done < <(machos)
# no game code (it is built on the player's Mac) and nothing of the game
if find "$app" -name 'libUnchained*' -o -name '*.xbe' -o -name '*.iso' -o -name 'x86_recomp*' | grep -q .; then
    echo "game code or game files inside the app" >&2; exit 1
fi
nm "$contents/MacOS/Unchained" | grep -q ' T ___imp__sub_' && { echo "recompiled code linked into the executable" >&2; exit 1; }
# no personal paths or details
for needle in "$HOME" "/Users/$(id -un)" "Claude Stuff" "proton.me" "devall96@"; do
    if grep -rlaF "$needle" "$app" >/dev/null 2>&1; then
        echo "\"$needle\" in: $(grep -rlaF "$needle" "$app" | sed "s|$stage/||" | head -5)" >&2; exit 1
    fi
done

# ---- sign, inside out ---------------------------------------------------------------------------------------------
while read -r f; do codesign --force --sign - --timestamp=none "$f"; done < <(machos)
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict "$app"

# ---- zip, sums, build info ----------------------------------------------------------------------------------------
# RecompLauncher takes the .app at the top of the zip with recomplauncher.json beside it. ditto keeps the bundle's
# signatures, symbolic links and attributes as they are.
cp recomplauncher.json "$stage/"
zip=$out/$name.zip
rm -f "$zip"
ditto -c -k --norsrc "$stage" "$zip"  # (the folder's contents: Unchained.app and recomplauncher.json at the top)
cat >"$out/BUILDINFO-macos.json" <<JSON
{
  "name": "Unchained",
  "version": "$version",
  "platform": "macos-arm64",
  "built_utc": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "unchained_commit": "$(git rev-parse HEAD)",
  "sdk_commit": "$(git -C sdk rev-parse HEAD)",
  "min_macos": "$min_macos",
  "moltenvk": "$(basename "$(readlink -f "$mvk")")",
  "vulkan_loader": "1.4.363.0",
  "llvm": "$(out/llvm-macos/clang --version | head -1)",
  "signing": "ad-hoc"
}
JSON
(cd "$out" && shasum -a 256 "$name.zip" BUILDINFO-macos.json >SHA256SUMS-macos.txt)
echo "$zip: $(du -h "$zip" | cut -f1); Unchained.app $(du -sh "$app" | cut -f1), macOS $min_macos+"
