# Unchained on macOS (Apple Silicon)

Unchained runs natively on Apple Silicon Macs: the game's code is recompiled for arm64 on your Mac, and it draws with
the same Vulkan renderer as on Windows and Linux, on Apple's Metal through
[MoltenVK](https://github.com/KhronosGroup/MoltenVK), which comes inside the app. Checked on a MacBook Air M4 (macOS
27): the title, a new profile, the whole opening and the first level, and the lobby walking and fighting, at a locked
60 fps, in a 30-minute session without an error. Intel Macs are not supported.

## Installing

**Needs:** a Mac with Apple Silicon (M1 or newer), macOS 14 Sonoma or newer, and about 5 GB of free space. Nothing
else: the compiler that builds the game's code comes inside the app, so you don't need Xcode or its command line tools.

1. Download **`unchained-<version>-macos-arm64.zip`** from the [latest release](https://github.com/devall96/Unchained/releases/latest)
   and open it. Move **Unchained.app** to your Applications folder (it works from anywhere, but there the first start
   is quicker).
2. **The first time you open it,** macOS says it *can't check it for malicious software*, because Unchained isn't
   signed with a paid Apple developer account. Open **System Settings → Privacy & Security**, scroll down and click
   **Open Anyway** next to Unchained, then confirm. You only do this once.
3. Unchained opens the Configuration app. On **GAME FILES**, choose your disc image or game folder. It checks the
   release, copies the files and builds the game's code once (about 20 seconds on an M4), with its progress on the
   same page.
4. Press **PLAY**. From then on Unchained starts straight into the game. **Hold Option (⌥) while you open it** to get
   the Configuration app again.

With [RecompLauncher](https://recomplauncher.com/game/unchained) on a Mac, install it there instead: it sets up the game
and keeps Unchained's data in its own folder.

## Where things are

| What | Where |
|---|---|
| Saves (the console's hard disk), settings, logs, screenshots, the game's files and the built game code | `~/Library/Application Support/Unchained` |
| Shader and pipeline caches | `~/Library/Caches/Unchained` (safe to delete; rebuilt as you play) |
| Started from RecompLauncher | its data folder for the game, for all of the above |
| A `portable.txt` beside Unchained.app | everything in that folder instead |

Nothing is ever written into the app itself, so it can be replaced by a new version at any time. In Finder, press
**⇧⌘G** and paste a path to get there.

## Differences from Windows and Linux

- **V-Sync:** MoltenVK presents only in sync (FIFO) or without it. **On** and **Adaptive** are in sync; **Fast** is in sync
  with the fewest frames queued (the least delay); **VRR** is the same as On, since macOS gives a game's window no
  variable refresh; **Off** is unsynced (it tears).
- **The first time a new material or effect shows up** it may hitch for a moment while Metal compiles it; it's kept
  in the cache, and later starts are smooth.
- **Points and sprites** are drawn without geometry shaders (Metal has none), by the vertex shader.
- **The renderer** is always Vulkan (Direct3D 12 is Windows only).
- **Keys:** the same as on the other systems; prompts name the Mac's keys (Return, Del, Opt).

## Troubleshooting

- **"Unchained is damaged and can't be opened"**: the download was changed or incomplete. Download the zip again.
- **"The game draws with Vulkan through MoltenVK … could not be started"**: the app is incomplete (or the Mac too old).
  Download it again and replace the app.
- **The first-start build seems stuck**: macOS holds programs from a download until they are approved; Unchained
  clears that for its own compiler, and runs it from `~/Library/Application Support/Unchained/compiler` when the app
  is still where it was downloaded. If it still stops, move Unchained.app to Applications and open it again.
- **Anything else**: the newest file in `~/Library/Application Support/Unchained/logs`, attached to an
  [issue](https://github.com/devall96/Unchained/issues), with your Mac's chip, memory and macOS version. A crash also
  leaves a report in `~/Library/Logs/DiagnosticReports`.

## Building it on a Mac

Needs the Xcode command line tools (`xcode-select --install`) and [Homebrew](https://brew.sh):

    brew install cmake ninja molten-vk vulkan-loader
    git clone --recursive https://github.com/devall96/Unchained.git && cd Unchained
    # put default.xbe in assets/ (or build from metadata/game with -DXBE_FROM_METADATA=ON)
    cmake --preset macos-release
    cmake --build out/build/macos-release

A development build uses Homebrew's Vulkan loader and MoltenVK and the system's clang to build the game's code. The
release app is made by **`tools/macos/package.sh [version]`**: it builds the executable from `metadata/game` (no copy of
the game needed), the clang and ld64.lld it carries (`tools/macos/build_llvm.sh`, LLVM 23.1.7 for macOS 14, about
10 minutes on an M4 the first time) and the Vulkan loader (`tools/macos/build_vulkan_loader.sh`), and writes
`out/release/unchained-<version>-macos-arm64.zip` with Unchained.app and `recomplauncher.json`. It checks that
nothing of the game and no personal path is inside, and signs the app ad-hoc. The release workflow
(`.github/workflows/release.yml`) does the same on a `macos-15` runner.

How the port works (16 KB pages, the game library's linking, the memory order of ARM) is described in the SDK's
commits on its `macos` branch. For hunting a suspected memory-order bug, `XBE_TSO_SAFE=1` builds and runs a slower
copy of the game's code with x86's ordering. `sdk/tools/tests/memory_test.cpp` tests the guest memory.
