<div align="right">

[![English](https://img.shields.io/badge/English-2ea44f)](README.md) [![Русский](https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-lightgrey)](README.ru.md)

</div>

# TrueFrame Overlay

**A ready-made overlay for RivaTuner Statistics Server (RTSS) that shows only what matters, calculated honestly:** your *real* FPS when frame generation is on, 1% Low, and the time between frames that actually reached the screen. One-click install, works in any game.

[![Release](https://img.shields.io/github/v/release/apbrandom/trueframe-overlay?include_prereleases&label=release)](https://github.com/apbrandom/trueframe-overlay/releases)
[![License: MIT](https://img.shields.io/github/license/apbrandom/trueframe-overlay)](LICENSE)
![Windows 10 | 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4)

<img src="docs/screenshot.png" alt="TrueFrame Overlay screenshot" width="320">

## Install

You need Windows 10 or 11. Takes about two minutes.

1. **Install RTSS and start it.** Get it from the [official Guru3D page](https://www.guru3d.com/download/rtss-rivatuner-statistics-server-download/). When RTSS is running, its icon is in the system tray next to the clock.
   You need *RivaTuner **Statistics Server***, not the old *RivaTuner v2.24*.
2. **Download TrueFrame** and unzip it:

   <!-- update the version in this link on every release -->
   [![Download TrueFrame v0.3.0-beta](https://img.shields.io/badge/Download-TrueFrame_v0.3.0--beta-2ea44f?style=for-the-badge)](https://github.com/apbrandom/trueframe-overlay/archive/refs/tags/v0.3.0-beta.zip)

3. **Run `TrueFrame Install`** in the unzipped folder and click **Yes** when Windows asks for administrator rights.
   If Windows warns about a downloaded file, click *Run* (or *More info → Run anyway*).
4. **In the TrueFrame window** click **Install** to use the detected settings, or **Customize** to pick the resolution, the style (detailed **panel** or compact **strip** at the top of the screen) and the language, with a live preview of how it will look.
5. **Start a game.** The overlay appears by itself. **Ctrl+Shift+F10** shows or hides it.

To remove TrueFrame, run **`TrueFrame Uninstall`**. It restores your previous RTSS settings.

Something went wrong? See [Troubleshooting](#troubleshooting).

## Why

With DLSS Frame Generation and similar technologies, an FPS counter shows the *generated* frame rate: "120 FPS" can mean only 60 frames rendered by the game, and input latency follows the real number.

TrueFrame detects frame generation automatically and shows both numbers: **`120 (60)`** = displayed (real). Without frame generation you see one number.

### Only what matters

Every number on the overlay is there because it answers a question you actually have while playing:

- **Real FPS** — how many frames the game really renders. Input latency follows this number, not the generated one.
- **1% Low** — the stutter you feel. An average can look great while the game still hitches.
- **Frametime graph of the frames that reached the screen** — smoothness as you see it, also correct with frame generation.
- **GPU load and the busiest CPU core** — where the limit is: GPU near 99% means the graphics card is the limit, one CPU core near 100% means the processor is.
- **Temperatures, clocks, power, memory** — turn yellow and red only when they need your attention.

Nothing else: no long sensor lists to read during a game.

## Features

- **Displayed and real FPS.** The real value in brackets appears only while frame generation is detected.
- **1% Low** FPS.
- **Frametime graph** of the frames that actually reached the screen, with average and worst frame time. Scrolls smoothly.
- **GPU:** load, temperature, clock, power, VRAM. **CPU:** load, busiest core, temperature, clock, power. **RAM:** used and load. Hardware names are filled in for every PC.
- **Yellow and red warnings** for high temperatures and loads.
- **Presets for 1080p, 1440p and 4K** with the same proportions on every screen.
- **Two styles:** a detailed panel (English or Russian) or a compact one-line strip at the top of the screen.
- **Battery level** in the strip on laptops and handhelds.
- **Only RTSS is needed.** No HWiNFO, no MSI Afterburner. Your previous RTSS settings are backed up.

## Change resolution, style or language

Run `TrueFrame Install` again and pick another resolution, style or language. It takes about 10 seconds.

All presets are already in RTSS, so you can also switch there: *Setup → Plugins → OverlayEditor → Setup → Layouts → Load*, then pick a file in `RTSS\Plugins\Client\Overlays`: `TrueFrame_1080p.ovl`, `TrueFrame_1440p.ovl` or `TrueFrame_4k.ovl` for the English panel, the same name with `_ru` for the Russian panel and with `_strip` for the strip.

The overlay does not resize itself: RTSS layouts use fixed pixel sizes. If you play different games at different resolutions, switch the preset with the game.

## Troubleshooting

- **"Unable to load driver RivaTuner64.sys" or a window titled "RivaTuner v2.24".** That is the wrong program: an old 2008 graphics card tuner with a similar name. Uninstall it, restart Windows and install RTSS ([step 1](#install)). Do not disable driver signature checks, it is not needed.
- **"RTSS was not found".** Install RTSS first. If it is installed in a custom folder, run `.\files\install.ps1 -RtssPath "D:\RTSS"` in PowerShell from the TrueFrame folder.
- **"MSI Afterburner is running".** Close Afterburner (check the system tray too) and run `TrueFrame Install` again.
- **You chose Russian but got English.** The installer could not draw the Russian words and fell back to English. Please [open an issue](https://github.com/apbrandom/trueframe-overlay/issues/new/choose) with a screenshot of the installer window.
- **No overlay in the game.** Press **Ctrl+Shift+F10**, check that RTSS is running (tray icon), and read the anti-cheat note below.

## Known limitations

- **Frame generation detection needs about 10 seconds** after you switch it on or off: it analyses the last 1024 frames.
- **The graph and the avg/max numbers are 3 seconds behind** by design. PresentMon, which provides the frame data, reports frames in batches with a variable lag; a fixed delay is what makes the graph scroll smoothly. The big FPS number is live.
- **Counter-Strike 2 and a few other games** (BF2042, Destiny 2) do not allow RTSS's own frame counter. TrueFrame then switches the big FPS number to PresentMon automatically, so it works, but it is 3 seconds behind like the graph. Games with strict anti-cheat (for example FACEIT) may block the RTSS overlay itself.
- **Beta, tested on one PC** (RTX 5070 Ti, Ryzen AI 9 HX 370). AMD and Intel graphics should work but are untested. The frame generation algorithm is validated on simulated frame data for 2x to 4x. Reports from other hardware and games are very welcome.

## Reporting a problem

Open an [issue](https://github.com/apbrandom/trueframe-overlay/issues/new/choose). The fastest way to get help: load the **debug** layout for your resolution (`files\overlays\TrueFrame_<resolution>_debug.ovl` in the TrueFrame folder), play for 30 seconds and attach a screenshot. Its extra lines show what the overlay has detected. A short *game compatibility report* is just as useful.

## More

- [How it works](docs/how-it-works.md): frame generation detection, 1% Low, the frametime graph, why Russian words are drawn as images.
- [Changelog](CHANGELOG.md)

<details>
<summary>What exactly does the installer change?</summary>

- Starts RTSS once if it is not running (a freshly installed RTSS prepares its settings on the first start), then closes it while it changes the settings.
- Copies the English layouts to `RTSS\Plugins\Client\Overlays\TrueFrame_*.ovl`, draws the Russian ones there (`TrueFrame_*_ru.ovl` plus a small `TrueFrame_*_ru.png` with the Russian words) and makes the one you chose the active OverlayEditor layout.
- Creates RTSS settings files that do not exist yet on a fresh RTSS install.
- Turns on the battery sensors of LibreHardwareMonitor, which comes with RTSS (for the battery level in the strip).
- Writes a short name of your CPU into the overlay (for example *Ryzen AI 9 HX 370* instead of *Ryzen AI 9 HX 370 w/ Radeon 890M*), so it fits the panel.
- Enables the OverlayEditor and HotkeyHandler plugins.
- Sets the OSD show/hide hotkey. If you already have one, it asks before replacing it.
- Saves a copy of every changed RTSS file as `*.overlay-backup` (first install only), then restarts RTSS.

Advanced options (run in PowerShell from the TrueFrame folder):

| Command | What it does |
|---|---|
| `.\files\install.ps1 -DryRun` | Shows what would be changed, changes nothing |
| `.\files\install.ps1 -Resolution 1440` | Skips the resolution question (`1080`, `1440`, `2160`) |
| `.\files\install.ps1 -Console` | Questions in the console instead of the setup window |
| `.\files\install.ps1 -Style strip` | Skips the style question (`panel`, `strip`) |
| `.\files\install.ps1 -Language ru` | Skips the language question (`en`, `ru`) |
| `.\files\install.ps1 -Hotkey "Ctrl+Alt+O"` | Another hotkey. `keep` leaves yours untouched, `none` clears it |
| `.\files\install.ps1 -RtssPath "D:\RTSS"` | RTSS installed in a non-standard folder |

**Manual install (English only):** in RTSS open *Setup → Plugins → OverlayEditor → Setup → Layouts → Load* and pick a file from the `files\overlays` folder. The Russian overlay needs the installer, because its words are drawn on your PC.

</details>

<details>
<summary>Building from source</summary>

All layouts are generated by one script, so the presets and both languages never drift apart (the words live in one table inside the script):

```
python tools/make_overlay.py --all files/overlays
```

This writes the English `.ovl` files and the Russian `*_ru.template` files. The installer turns a template into a finished overlay with [`files/TextSprites.ps1`](files/TextSprites.ps1).

</details>

## Credits

- [RivaTuner Statistics Server](https://www.guru3d.com/download/rtss-rivatuner-statistics-server-download/) by Alexey Nicolaychuk (Unwinder). TrueFrame is a layout for its OverlayEditor plugin and contains no RTSS code or files.
- [PresentMon](https://github.com/GameTechDev/PresentMon) by Intel, shipped with RTSS, provides the frame timing data.
- This project is not affiliated with Guru3D, MSI, NVIDIA or Intel.

## About

Made by Vadim ([@apbrandom](https://github.com/apbrandom)). Developed with the help of an AI assistant (Claude by Anthropic); the problem definition, design decisions and in-game testing are mine.

## License

[MIT](LICENSE)
