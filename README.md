<div align="right">

[![English](https://img.shields.io/badge/English-2ea44f)](README.md) [![Русский](https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-lightgrey)](README.ru.md)

</div>

# TrueFrame Overlay

A minimalist overlay for RivaTuner Statistics Server (RTSS) with labels in English or Russian.

[![Release](https://img.shields.io/github/v/release/apbrandom/trueframe-overlay?include_prereleases&label=release)](https://github.com/apbrandom/trueframe-overlay/releases)
[![License: MIT](https://img.shields.io/github/license/apbrandom/trueframe-overlay)](LICENSE)
![Windows 10 | 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4)

<img src="docs/screenshot.png" alt="TrueFrame Overlay: English and Russian panels, strip">

<sub>Left to right: English panel, Russian panel, Russian panel without frame generation. Bottom: the strip style.</sub>

<details>
<summary><b>How it looks in a game</b></summary>

<img src="docs/ingame.jpg" alt="TrueFrame Overlay in GTA V">

<sub>Russian panel in GTA V, 3840×2160, frame generation x2.</sub>

</details>

## Design

- **Two styles:** a panel in the corner of the screen or a one-line strip at the top.
- **English or Russian** labels.
- **Presets for 1080p, 1440p and 4K** with the same proportions.
- **Colour warnings:** values turn yellow or red at high temperatures and loads.
- **GPU and CPU names** are filled in automatically and shortened to fit the panel.

## What it shows

- **FPS.** With frame generation (DLSS, FSR) on, a small line under it shows the base frame rate and the multiplier: `Base 60  FG x2`.
- **1% Low.**
- **Frametime graph** with average and maximum values.
- **GPU:** load, temperature, clock, power, VRAM.
- **CPU:** load, busiest core, temperature, clock, power.
- **RAM:** used memory and load.
- **Battery level** on laptops and handhelds (in the strip).

## Reading the numbers

**Base FPS.** PresentMon (part of RTSS) counts every frame shown on the screen, generated ones included. TrueFrame detects the frame generation multiplier from the rhythm of the frames: with FG x2 every game frame is followed by one generated frame with a near-zero interval, with x3 by two. Base FPS = displayed FPS / multiplier. It is the number of frames the game renders itself, and input latency follows it.

- Base FPS is lower than FPS with frame generation off: frame generation itself uses part of the GPU. To judge GPU performance, turn frame generation off.
- The multiplier is detected from the last 1024 frames, so after a change it updates within about 10 seconds. This happens when frame generation is switched on or off, and also in menus, on pause or loading screens, where games often turn frame generation off or cap FPS. During these seconds base FPS and the multiplier may be off; they recover by themselves.
- Driver-level frame generation (AMD Fluid Motion Frames, NVIDIA Smooth Motion) may not be detected.

**1% Low.** The FPS of the slowest 1% of the last ~1000 frames. If 1% Low is far below FPS, the game stutters even when the average FPS is high.

**Frametime.** The interval between frames shown on the screen. A flat line means smooth motion, spikes are stutters. "avg" is the average over the last second, "max" the worst frame of the last 5 seconds.

**CPU usage** is the average load of all cores. **Max core** is the load of the busiest core. Many games are limited by one or two cores: total usage can be 25% while one core is at 100%.

**What limits FPS:**

- GPU usage at 95–99%: the GPU is the limit. This is normal.
- GPU usage clearly lower and max core near 100%: the CPU is the limit.
- Both GPU and CPU usage low: most likely an FPS cap or V-Sync is on.

**Colours.** Values turn yellow and red at GPU temperature from 75 and 85 °C, CPU temperature from 85 and 95 °C, CPU usage from 85 and 95%, max core from 90 and 98%, RAM from 85 and 95%.

## Install

You need Windows 10 or 11 and RTSS.

1. **Install and start RTSS** from the [official Guru3D page](https://www.guru3d.com/download/rtss-rivatuner-statistics-server-download/). When it is running, its icon is in the system tray next to the clock.
   You need *RivaTuner **Statistics Server***. The old *RivaTuner v2.24* will not work.
2. **Download TrueFrame** and unzip it:

   <!-- update the version in this link on every release -->
   [![Download TrueFrame v0.3.0-beta](https://img.shields.io/badge/Download-TrueFrame_v0.3.0--beta-2ea44f?style=for-the-badge)](https://github.com/apbrandom/trueframe-overlay/archive/refs/tags/v0.3.0-beta.zip)

3. **Run `TrueFrame Install`** and allow it to run as administrator.
   If SmartScreen shows a warning, click *More info → Run anyway*.
4. **In the installer window** click **Install** to use the default settings, or **Customize** to choose the resolution, style and language with a live preview.
5. **Start a game.** Press **Ctrl+Shift+F10** to show or hide the overlay.

To remove TrueFrame, run **`TrueFrame Uninstall`**. It restores your previous RTSS settings.

## Compatibility

- **Beta.** Tested on one PC: RTX 5070 Ti and Ryzen AI 9 HX 370. Not tested on AMD or Intel graphics.
- **Counter-Strike 2 is not supported yet:** the overlay does not appear in the game. A fix is in progress.
- **Games with strict anti-cheat** (for example via FACEIT) may block the RTSS overlay.
- **The graph and average values are 3 seconds behind** by design: frame data arrives unevenly, and the delay keeps the graph smooth. The main FPS number is live.

## Change resolution, style or language

Run `TrueFrame Install` again and choose other settings.

All presets are already in RTSS, so you can also switch there: *Setup → Plugins → OverlayEditor → Setup → Layouts → Load*, then pick a file in `RTSS\Plugins\Client\Overlays`: `TrueFrame_1080p.ovl`, `TrueFrame_1440p.ovl` or `TrueFrame_4k.ovl` for the English panel, the same name with `_ru` for the Russian panel and with `_strip` for the strip.

The overlay does not resize itself: RTSS layouts use fixed pixel sizes. If you play different games at different resolutions, switch the preset with the game.

## Troubleshooting

- **"Unable to load driver RivaTuner64.sys" or a window titled "RivaTuner v2.24".** A different program is installed: an old graphics card tuner with a similar name. Uninstall it, restart Windows and install RTSS ([step 1](#install)).
- **"RTSS was not found".** Install RTSS first. If it is installed in a custom folder, run `.\files\install.ps1 -RtssPath "D:\RTSS"` in PowerShell from the TrueFrame folder.
- **"MSI Afterburner is running".** Close Afterburner (check the system tray too) and run `TrueFrame Install` again.
- **You chose Russian but got English.** The installer could not draw the Russian words and fell back to English. Please [open an issue](https://github.com/apbrandom/trueframe-overlay/issues/new/choose) with a screenshot of the installer window.
- **No overlay in the game.** Press **Ctrl+Shift+F10**, check that RTSS is running and see [Compatibility](#compatibility).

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

Made by Vadim ([@apbrandom](https://github.com/apbrandom)). Developed with the help of an AI assistant (Claude by Anthropic); the problem definition, design and testing are mine.

## License

[MIT](LICENSE)
