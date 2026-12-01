**Unchained 0.1.3**: a controller fix. **Cheap and generic controllers now work without Xbox controller emulation.** Gameplay and the picture are the same as 0.1.2.

> **Bring your own copy.** No game files are included. You need your own *Whiplash* for the original Xbox (USA), as a disc image or its extracted files. The game's code is built on your PC from your copy the first time you start it.

## Downloads

| File | For |
| --- | --- |
| `Unchained-0.1.3-Windows-x64-Setup.exe` | Windows 10 / 11: the installer (for your user only, no admin) |
| `Unchained-0.1.3-Windows-x64.zip` | Windows: portable, extract and run |
| `Unchained-0.1.3-Linux-x86_64.AppImage` | Linux and Steam Deck: one file, everything inside |
| `SHA256SUMS.txt` | Checksums |

Unchained isn't code-signed yet, so Windows SmartScreen may warn on the first run (More info → Run anyway).

## What's new

- **Generic controllers on Windows.** Many inexpensive pads only speak DirectInput, and Unchained didn't listen to it, so they weren't seen at all unless a tool made them look like an Xbox pad. Now they are. Xbox pads go through XInput, so their triggers still work separately; PlayStation and Switch pads are read as before.
- **A layout for pads SDL doesn't know.** A controller with no entry in SDL's database gets the layout most PC controllers share (X A B Y on the first four buttons, shoulders, triggers, Back, Start, the D-pad on the hat). The log names the pad and its ID.
- **Your own layouts.** If a pad's buttons come out mixed up, put its line from the community's [gamecontrollerdb.txt](https://github.com/mdqinc/SDL_GameControllerDB) in a file called `gamecontrollerdb.txt` next to Unchained, and it's read at start-up.

Thanks to the player who reported their HOCO GA3 through RecompLauncher.

## How it was tested

On Windows 11 with an Xbox Series controller and a DualSense: both connect, unplug and reconnect in the same port as before. A pad with no known layout was simulated with SDL's virtual controller: it gets the layout and its buttons, D-pad and sticks read correctly. Not tested: a real generic DirectInput pad (please report how yours behaves), a Switch Pro controller, and the Linux build with a generic pad (Linux already read them; only the layout for unknown pads is new there).

## Known issues

The same as 0.1.2: some of the partner's spoken lines don't play yet, the lab's wall-lamp beams flicker at some distances, only the opening levels have been played through, and the frame cap stays at 60 by default.

*Unchained is a fan project, not affiliated with Crystal Dynamics, Eidos, Square Enix, Embracer Group or Microsoft. Made with AI: written by Claude (Anthropic) through Claude Code, directed and played by devall96.*
