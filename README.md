# Queen's Domain for Mac

Play the Windows (GOG) version of **Queen's Domain** on an Apple silicon Mac as an ordinary Mac app. It runs through Wine 10 and DXMT, which translates DirectX 11 to Metal.

- Opens in a window (80% of your screen) at full Retina resolution, or fullscreen if you prefer
- Saves are in a normal folder, `~/Documents/Queens Domain Saves`
- The app takes on the game's own icon after install
- Controllers work through SDL (an Xbox controller is confirmed by community reports)
- Includes the community fixes for the startup hang and for mouse-wheel jitter

> This is an unofficial community project. It is not affiliated with or endorsed by the game's developers or GOG.
> **No game files are included**: you need your own copy of Queen's Domain from [GOG](https://www.gog.com/).

## Requirements

- A Mac with Apple silicon (M1 or later). It was tested on an M1 Pro running macOS 27.
- Rosetta 2. The installer offers to install it if it's missing.
- About 4 GB of free disk space: 1 GB for the runtime and 2 GB for the game.
- Queen's Domain from GOG: the offline installer (`setup_queens_domain_….exe`) or an already-installed Windows game folder.

## Install

Open **Terminal** and paste:

```sh
curl -fsSL https://raw.githubusercontent.com/jonaslsaa/queens-domain-mac/main/install.sh | bash
```

This puts **Queens Domain.app** in `~/Applications`. The installer downloads three things:

- the small app shell from this repository's [latest release](https://github.com/jonaslsaa/queens-domain-mac/releases/latest);
- Wine 10, the [Sikarugir](https://github.com/Sikarugir-App) build;
- [DXMT](https://github.com/3Shain/dxmt).

Wine and DXMT come straight from their official releases, and their SHA-256 checksums are verified. The download is about 300 MB and takes a few minutes.

To update later, run the same command again. Your settings and saves are kept.

## First launch

1. Open **Queens Domain** from `~/Applications`, Launchpad or Spotlight.
2. Choose **GOG Installer…** and pick `setup_queens_domain_….exe`. If you already have the Windows game files, choose **Game Folder…** and pick the folder that contains `QueensDomain.exe`.
3. The app installs the game and the Visual C++ runtime, which takes a few minutes on first launch only. The game then starts.

Later launches go straight into the game.

## Settings

Edit `~/Library/Application Support/Queens Domain/config.sh`. To restore the defaults, delete that file.

| Setting | Default | Meaning |
|---|---|---|
| `FULLSCREEN` | `0` | `1` = fullscreen, `0` = window |
| `WINDOW_SIZE` | empty | Window size in pixels, e.g. `"2560x1440"`. Empty = 80% of the screen width, 16:9 |
| `RETINA` | `1` | `1` = full Retina resolution, `0` = scaled resolution (faster on smaller GPUs) |
| `METAL_HUD` | `0` | `1` = show Apple's Metal performance HUD (fps, frame times) |
| `EXTRA_ARGS` | empty | Extra command-line arguments for the game |
| `BACKEND` | `dxmt` | Graphics backend; see below |

To choose a backend for a single launch, hold **Option** while opening the app.

| Where | What |
|---|---|
| `~/Documents/Queens Domain Saves` | Save games, linked to the Unreal `Saved/SaveGames` folder |
| `~/Library/Application Support/Queens Domain/` | Game install (`game/`), Wine prefix, settings, `Saved/Config` |
| `~/Library/Logs/Queens Domain/` | Launch logs (the last 10 are kept) |

## Performance

On an M1 Pro with 16 GB, DXMT ran the intro at about 116 fps in fullscreen at 3456×2234, limited by the 120 Hz screen.

The first time an effect or area appears there may be a short hitch while shaders compile. If gameplay dips on a smaller Mac, try `RETINA=0` or a smaller `WINDOW_SIZE`.

## Troubleshooting

- **Nothing happens or the game doesn't start:** check the newest log in `~/Library/Logs/Queens Domain/`.
- **"Apple could not verify…":** this shouldn't happen when you install with the command above. If you copied the app from somewhere else, run `xattr -dr com.apple.quarantine ~/Applications/"Queens Domain.app"`.
- **Start over without losing saves:** delete `~/Library/Application Support/Queens Domain/prefix-dxmt`. The next launch rebuilds it.
- **No sound with a multi-channel USB audio interface:** set the Mac's output to the built-in speakers or headphones. Community reports show Wine struggling with interfaces that have many unlabeled outputs.

## Uninstall

```sh
rm -rf ~/Applications/"Queens Domain.app" ~/Library/Application\ Support/"Queens Domain" ~/Library/Logs/"Queens Domain"
rm ~/Documents/"Queens Domain Saves"   # removes the link only; saves were inside Application Support
```

Back up `~/Library/Application Support/Queens Domain/Saved/SaveGames` first if you want to keep your saves.

## How it works

`Queens Domain.app/Contents/MacOS/QueensDomain` is a bash launcher. It:

1. creates a Wine prefix on first run;
   - applies the game-specific fixes: `winegstreamer` is disabled for the game exe (startup hang) and `UsePreciseScrolling=N` (wheel jitter);
   - registers DXMT's DLLs;
2. maps the shared game folder as drive `D:` and links Unreal's `Saved` folder to a Mac folder;
3. installs the game from the GOG installer (Inno Setup, run silently) or copies an existing game folder;
4. installs the Visual C++ runtime from the game's own `UE4PrereqSetup_x64.exe`;
5. pins windowed or fullscreen mode in `GameUserSettings.ini`, because the game ignores `-windowed`;
6. starts `QueensDomain-Win64-Shipping.exe -dx11`, with a watchdog that cleans up if Wine hangs after the game quits.

## Building from source

Requires the Xcode Command Line Tools (`xcode-select --install`).

```sh
scripts/build-app.sh                 # builds ~/Applications/Queens Domain.app, including the runtime
scripts/package-release.sh           # builds dist/Queens-Domain-app.zip (the release asset)
runtime/build-runtime.sh <dir>       # only the Wine + DXMT runtime
bench/bench.sh -s menu               # benchmark backends using the Metal HUD
```

`tests/gfxtest.cpp` is a small DX11/DX12 test window for checking a runtime without the game. Build it with mingw-w64; the command is in the file header.

### Optional: Apple D3DMetal backends

The launcher also supports Apple's D3DMetal (from the Game Porting Toolkit), as `d3dmetal-dx11` and `d3dmetal-dx12`. It isn't shipped here because of Apple's license. If you have a GPTK 3 Wine build, place it at `Queens Domain.app/Contents/Resources/wine`, with `bin/wine64` inside. The backends then appear in the Option-click picker. In our tests DXMT performed as well or better.

## Credits

- [Wine](https://www.winehq.org/) (LGPL-2.1+), macOS build by [Sikarugir](https://github.com/Sikarugir-App/Engines)
- [DXMT](https://github.com/3Shain/dxmt) by Feifan He for CodeWeavers (LGPL-2.1+)
- Runtime libraries (GnuTLS, FreeType, SDL2, GStreamer, …) from the [Sikarugir Template](https://github.com/Sikarugir-App/Template)
- Community compatibility reports on [Highball](https://gethighball.com/games/queens-domain)

See [THIRD_PARTY.md](THIRD_PARTY.md). The scripts and tools in this repository are MIT licensed; see [LICENSE](LICENSE).
