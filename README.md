**English** · [Русский](README.ru.md)

# Cry of Fear — native macOS (Apple Silicon) port

Cry of Fear running **natively** on Apple Silicon Macs: no Wine, no CrossOver, no Rosetta for
the renderer. Built on top of the open-source GoldSrc reimplementation **Xash3D FWGS**
(fork with Cry of Fear support) plus game libraries from **HLSDK-portable**.

![logo](assets/logo.jpg)

## What this repository contains

- `build.sh` — one-command build: clones the two source repos at pinned commits, applies the
  patches, builds everything, assembles a ready `Cry of Fear.app` and signs it ad-hoc.
- `patches/engine.patch` — engine changes (see below).
- `patches/client.patch` — game library changes (see below).
- `assets/logo.jpg` — project logo.

**Game data is not included.** Cry of Fear is free on Steam; you download it yourself and point
the build at it. Nothing from Team Psykskallar's assets is redistributed here.

## Requirements

- Apple Silicon Mac, macOS 11 or newer
- Xcode Command Line Tools (`xcode-select --install`), `git`, `python3`
- ~2 GB free disk for the build tree, plus ~4.5 GB for the game data

## Build

```sh
git clone <this repo> cof-native-macos
cd cof-native-macos
chmod +x build.sh
./build.sh --game-dir "/path/to/Cry of Fear"
```

The script downloads SDL2 automatically if you don't pass `--sdl2`.
Result: `dist/Cry of Fear.app` — drag it to `/Applications` and run.

Without `--game-dir` the bundle is produced empty; drop your `cryoffear/` folder into
`Cry of Fear.app/Contents/Resources/` afterwards.

## Getting the game files (no Wine needed)

Cry of Fear is Windows-only on Steam, but the files can be downloaded on macOS with SteamCMD:

```sh
brew install --cask steamcmd
steamcmd +login <your_steam_login> +app_update 223710 validate +quit
```

(223710 is the Cry of Fear app id; the game is free, a free Steam account is enough.)
Then `--game-dir` points at `…/steamapps/common/Cry of Fear`.

## What the port changes

Engine (`patches/engine.patch`):

- prefers `gfx/conchars.png` over the wad bitmap font (the game ships a non-standard
  `CONCHARS` lump that Xash3D rejects, which used to render as garbage);
- keeps the engine console enabled on macOS (the app bundle cannot receive `-console`);
- disables window resizing on macOS (maximizing mid-game blanks the game renderer);
- starts borderless fullscreen and no longer re-creates the video mode when the window
  loses/gains focus (on macOS that froze the game renderer, e.g. when pressing volume keys);
- adds `zm_bright` (1.0–2.0) — brightness for the 3D scene only, HUD untouched;
- adds a small control channel: commands written to `/tmp/xash_cmd` are executed next frame
  (this is how the helper scripts drive the game).

Game libraries (`patches/client.patch`):

- server-side `noclip` (the mod removed it) — driven by the `zm_fly` cvar;
- `zm_weapons` console command — gives every weapon and ammo, bypassing the donator check;
- font fixes: assigns the bitmap scheme font to labels and buttons that previously fell back
  to a Windows-only system font (save game list, campaign list, difficulty checkbox);
- removes the "Ported By SiemON" watermark.

## Helper scripts (optional)

While the game is running:

```sh
./scripts/cof 'map c_apartment1'   # any console command
./scripts/cof noclip
./scripts/fly                      # toggle flight
./scripts/cofcon                   # interactive console in a terminal
```

In-game console works too (`~`).

## Known limitations

- Window cannot be resized / maximized: the game renderer does not survive a window resize.
  Use windowed mode or fullscreen from the video options.
- In-game brightness slider is inert (the mod's own renderer ignores engine gamma);
  use `zm_bright` or the in-game flashlight.
- HUD numbers are drawn by the game's own font path and stay small; `con_fontscale` only
  affects the engine console/notifications.

## License

The port is distributed under **GPLv3** (see `LICENSE`), because it links GPLv3 code:
Xash3D FWGS and HLSDK-portable. Game assets © Team Psykskallar, not included.

## Credits

- Xash3D FWGS team, and `SiemON-SMX` for the Cry of Fear engine fork and HLSDK port
- Team Psykskallar — Cry of Fear
- SDL2, libsdl.org
