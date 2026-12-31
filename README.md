# RE4-LocalCoop

Local co-op for **Resident Evil 4 (2005, Steam UHD)** on a single PC: two copies of the game side by side, one played with keyboard and mouse, the other with a controller. [re4net](https://www.nexusmods.com/residentevil4/mods/975) handles the online co-op between the two copies; this project lays out the windows, splits the input devices and sorts out the audio.

![Two copies of RE4 running side by side, one per player](docs/split-screen.jpg)

*Early build using the old 800 × 600 windows. v1.0 fills the screen (see [Screen layouts](#screen-layouts)).*

> Experimental. Not affiliated with Capcom or the re4net team. This repository contains only its own code and documentation; the game and every mod it relies on are downloaded separately.

| Window | Folder | Device | Role |
| --- | --- | --- | --- |
| Left / top | CoopP2 | Keyboard and mouse | Host |
| Right / bottom | CoopP1 | XInput controller | Guest |

Keep the keyboard window focused. The keyboard follows Windows focus, while the controller window keeps reading the pad in the background. The plugin combines the input-hooks capture filter with turning XInput 1.3 and 1.4 off inside the keyboard process. Two independent keyboards are not supported.

## Features

- Two game windows on one PC, one keyboard player and one controller player.
- Full-screen split on one monitor (stacked 32:9 halves or side-by-side 16:9), or one player per monitor.
- Monitor detection at real resolution, ignoring Windows display scaling.
- Music and cutscenes play once instead of twice.
- Separate save folders for each player, and `config.ini` restored after launch.

## Requirements

- Resident Evil 4 UHD, Steam version 1.1.0, Windows and Microsoft GameInput.
- [re4net](https://www.nexusmods.com/residentevil4/mods/975) (v364 tested), installed in both copies. It ships the plugin loader, input-hooks and bio4-tweaks this project uses.
- An XInput controller.
- [Zig 0.13.0](https://ziglang.org/download/) only if you build the plugin from source. The [v1.0 release](https://github.com/kazah-png/RE4-LocalCoop/releases/tag/v1.0) includes a prebuilt DLL.

## Setup

1. Launch the game once from Steam, close it and back up your save.
2. Next to `Bin32`, make two copies of that folder named `CoopP1` and `CoopP2`. Install re4net in each copy. Leave `Bin32` untouched.
3. Start each copy once on its own so re4net generates its TOML files, then close them.
4. Download the release zip (or build it yourself, see below) and run, from PowerShell in this folder, adjusting the path to your library:

```powershell
$env:RE4_GAME_ROOT = 'D:\SteamLibrary\steamapps\common\Resident Evil 4'
.\tests\check.ps1
.\install.ps1 -GameRoot $env:RE4_GAME_ROOT
.\RE4.ps1 -Check
.\RE4.ps1
```

To build the plugin yourself, run `.\build.ps1` before `.\tests\check.ps1` (pass `-Zig <path>` if `zig` is not on your PATH).

Wait for both windows to reach the main menu before closing the console. The launcher writes each window's resolution to `config.ini` right before starting it, restores the file afterwards, and points each copy at its own save folder. If the launch is interrupted, look for `config.ini.before-coop` in `Documents\My Games\Capcom\RE4`.

## Screen layouts

The launcher detects your monitors and places each window borderless. `-Check` prints the monitors and the planned layout without starting the game.

| Option | When | Result on 1920 × 1080 |
| --- | --- | --- |
| `-Layout DualMonitor` | Default with two or more monitors | Each player gets a whole monitor. The left one is the keyboard player |
| `-Layout Stacked` | Default with one monitor (also `-Split`) | Top/bottom split, two 1920 × 540 (32:9) windows that fill the screen |
| `-Layout SideBySide` | One monitor, side by side | Two 960 × 540 16:9 windows, centred vertically |
| `-Layout Windowed` | The original layout | Two 800 × 600 windows in the middle |

Extra options:

- `-Monitor 1` picks the monitor to split (0 is the primary, the rest go left to right).
- `-Swap` swaps the keyboard and controller windows.
- `-KeepTaskbar` uses only the work area, so the taskbar stays visible.

`Stacked` relies on the bio4-fixes ultrawide fix (`display.aspect_ratio`), which the launcher turns on. A half-screen 8:9 window is not a shape that fix supports, which is why one-monitor splits are stacked by default. If you see black bars, check that `display.aspect_ratio` is `true` in both copies, or try `-Layout SideBySide`.

## Audio

Both copies run the same world, so each one plays its own music, cutscenes and nearby effects, and everything is heard twice with a slight delay. The launcher sets the controller copy's volume through bio4-qol (`audio.volume`):

| Option | Keyboard copy | Controller copy |
| --- | --- | --- |
| `-Audio Effects` (default) | Everything | Sound effects only, no music or cutscenes |
| `-Audio Muted` | Everything | Silent |
| `-Audio Full` | Everything | Everything |

With one set of speakers the two players' sound effects always mix. If each player has headphones, run with `-Audio Full` and send each `bio4.exe` to a different output in Windows Settings → System → Sound → Volume mixer. In `Effects` mode the merchant is silent in the controller copy, because bio4-qol groups his voice with cutscenes.

## Connecting and testing

1. In the keyboard window choose Multiplayer → Host → New game. The lobby may be visible to Steam friends.
2. In the controller window choose Multiplayer → Connect and pick the LAN lobby, or try 127.0.0.1 on port 7777.
3. Once you see 2/2, pick the character under Character, focus the keyboard window again and confirm Start on the host.
4. Test the D-pad in the menu, then the stick and W separately in game. Each device should only move its own player. Also try both at once and coming back from Alt+Tab. Seeing your partner move over the network is normal; watch which camera or menu cursor reacts.
5. Each copy writes diagnostics to `plugins/local-coop/local-coop.log`. Look for `v2 keyboard ready` in CoopP2 and `v2 pad ready` in CoopP1. A `Background pad input received` line confirms the plugin read the pad, not that the game applied it. Do not publish logs, dumps or saves.

## Uninstalling

Close both copies. To play normally again, start the game from Steam (it uses `Bin32`). To remove the plugin, move both `plugins/local-coop` folders out of `plugins`. Keep `save` and `plugins/re4net/saved` if you want to keep your progress. `install.ps1` leaves a `bio4-qol.toml.pre-localcoop` backup in each copy if you want to restore the previous settings.

## Project layout

| Path | Purpose |
| --- | --- |
| `src/local-coop.c` | The plugin: per-process controller gating for the two copies |
| `src/plugin.toml` | Plugin manifest for the loader shipped with re4net |
| `RE4.ps1` | Launcher: layouts, audio, saves, starts both copies |
| `coop-lib.ps1` | Shared helpers (layout maths, TOML edits) |
| `install.ps1` | Copies the plugin into both game copies |
| `build.ps1` | Builds the 32-bit DLL with Zig |
| `tests/check.ps1` | Tests for the helpers, script syntax and the DLL architecture |

## Credits

- **[re4net](https://www.nexusmods.com/residentevil4/mods/975)** by **souptime333** ([soup-2 on GitHub](https://github.com/soup-2/re4net)): the multiplayer mod that synchronises the campaign. It also ships the plugin loader, input-hooks, bio4-sdk and bio4-tweaks (bio4-fixes and bio4-qol), all of which this project relies on. None of their files are included or modified here; please get re4net from its official page and follow its permissions.
- **[re4_tweaks](https://github.com/nipkownix/re4_tweaks)** by **nipkownix** and **emoose**, with contributors: years of fixes and research for the UHD port. re4net ships a compatible build of it.
- **[Zig](https://ziglang.org/)**: the toolchain used to cross-compile the plugin.
- **Capcom**: Resident Evil 4. Screenshots are from the game and belong to Capcom.

## License

The code in this repository is released under the [MIT License](LICENSE). It covers only this project's own files, not the game or the mods listed above.
