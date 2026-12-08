**Unchained 0.1.4**: a setup fix and smoother frames. **Disc images made with extract-xiso, your own disc's included, are no longer turned away as "a different release"**, and frames are paced more evenly when the cap matches a high refresh rate screen. Gameplay and the picture are the same as 0.1.3.

> **Bring your own copy.** No game files are included. You need your own *Whiplash* for the original Xbox (USA), as a disc image or its extracted files. The game's code is built on your PC from your copy the first time you start it.

## Downloads

| File | For |
| --- | --- |
| `Unchained-0.1.4-Windows-x64-Setup.exe` | Windows 10 / 11: the installer (for your user only, no admin) |
| `Unchained-0.1.4-Windows-x64.zip` | Windows: portable, extract and run |
| `Unchained-0.1.4-Linux-x86_64.AppImage` | Linux and Steam Deck: one file, everything inside |
| `unchained-0.1.4-macos-arm64.zip` | macOS on Apple Silicon (M1 or newer, macOS 14 or newer): Unchained.app, new in 0.1.4. See [macOS](https://github.com/devall96/Unchained/blob/main/docs/macos.md) |
| `SHA256SUMS.txt` | Checksums |

Unchained isn't code-signed yet, so Windows SmartScreen may warn on the first run (More info → Run anyway).

## What's new

- **Copies made with extract-xiso now work.** extract-xiso, and lots of tools built on it, changes one byte in `default.xbe` when it makes or rewrites a disc image: it patches out the disc check. Unchained saw that copy as another release and stopped setup with an error. Now it sets the byte back and runs the copy as the USA release it is. Only that one byte is set back, and only when the result is exactly the supported release, so other releases are still refused with a clear message.
- **Smoother frame pacing on high refresh rate screens.** With V-Sync On or Adaptive and the frame cap at or above your screen's refresh rate (say 144 on a 144 Hz screen), the screen now paces the frames instead of a timer. The timer could drift against a screen running at 144.1 Hz and hold a frame every few seconds.
- **Fewer hitches the first time effects show up.** Particle and sprite effects are now built ahead with the rest of the shaders (Vulkan), instead of the first time each one appears.
- **Releases are built on GitHub.** The release files are now built by GitHub Actions from the project's source alone, with no game files anywhere: the build uses a list of the game's function names and addresses, never the game itself. Your game's code is still built on your PC from your own copy.

Thanks to the players who reported these through RecompLauncher.

## How it was tested

Less than usual, so please report how it runs for you, including "it works". This release was built on GitHub, not on a PC with the game, and **the Windows files weren't run on Windows before release.**

- **Linux, by script:** the AppImage attached here was run on Ubuntu 26.04 (AMD, Vulkan) with a Redump disc image. Setup built the game's code in 10 seconds. Then scripted controller input made a new profile, went through the opening and into the first level, where the characters stood and walked. Its screenshots were checked: the picture and the particle effects (the sparks around the characters) look right, the logs have no errors, nothing crashed, and it held 60 fps, with hitches only at loads and at the test's own screenshots. The first level built no new shaders when it was reached the first time. Nobody played it with a controller in hand.
- **Windows:** built by GitHub and not started at all. It holds the same files as 0.1.3, built with Visual Studio 2022 this time.
- The extract-xiso fix has a unit test: a patched copy comes back byte for byte as the original, and an untouched copy, any other byte at that spot or another release are left alone.
- The frame pacing change was checked against a simulated display: no held frames at 144.1 Hz or 60.05 Hz, where 0.1.3 held one every 10 to 15 seconds. Not yet checked on a real 144 Hz screen.

## Known issues

The same as 0.1.3: some of the partner's spoken lines don't play yet, the lab's wall-lamp beams flicker at some distances, only the opening levels have been played through, and the frame cap stays at 60 by default. On Direct3D 12, particle effects are still built the first time they appear.

*Unchained is a fan project, not affiliated with Crystal Dynamics, Eidos, Square Enix, Embracer Group or Microsoft. Made with AI: written by Claude (Anthropic) through Claude Code, directed and played by devall96.*
