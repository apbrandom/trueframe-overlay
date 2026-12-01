# Changelog

All notable changes to this project are documented here. Versions follow [Semantic Versioning](https://semver.org/).

## [0.3.0-beta] - 2026-11-03

### Added
- **Setup window**: shows what will be installed (detected resolution, Windows language) with a live preview; **Install** uses these defaults, **Customize** lets you pick the resolution, style and language with the mouse or the arrow keys. In Russian when Windows is in Russian. The console questions remain as a fallback (`-Console`).
- **Strip style**: one compact line at the top of the screen with FPS (and the frame generation multiplier), 1% Low, a mini frametime graph, GPU, CPU and RAM. It uses only abbreviations and units, so it works for every language. Chosen in the installer (`-Style strip`).
- **Battery level** in the strip on laptops and handhelds, from LibreHardwareMonitor that comes with RTSS (the installer turns its battery sensors on). Hidden on PCs without a battery.

### Changed
- Cleaner design: the GPU and CPU sections are titled with the hardware name itself (larger and easier to read than the small grey line before), sections are separated by thin lines, and 1% Low is a regular row under the FPS number. The VRAM and RAM size next to the section titles is gone (it repeated the memory rows), totals are rounded (`6.2 / 16 GB`). The header shows only the time.
- **Frame generation line** instead of brackets: a small grey line under the FPS number shows the base frame rate and multiplier (`Base 60  FG x2`), `FG off` without frame generation, `FG: detecting...` while there is no data yet. The word "FPS" next to the number is smaller than the number.
- **1% Low** is now calculated from the frames that reached the screen, like the graph, so it matches the big FPS number with frame generation.
- Russian overlay: units are in Russian too (МГц, Вт, ГБ, мс).
- The installer writes a short CPU name into the overlay (no vendor words, no built-in graphics, very long names cut with "..."), because RTSS's own CPU name could run past the edge of the panel.
- Cleaner download: the archive holds only **TrueFrame Install**, **TrueFrame Uninstall**, the README files, the license and a `files` folder. Developer and GitHub service files are left out.
- `install.cmd` / `uninstall.cmd` are now `TrueFrame Install.cmd` / `TrueFrame Uninstall.cmd`; the installer script, `TextSprites.ps1` and the overlays moved to `files/`.
- The installer starts RTSS once if it is not running, so a freshly installed RTSS can prepare its settings, and asks RTSS to close normally before changing them.
- README: install-first layout with a download button; the steps say to start RTSS first.

### Fixed
- **Counter-Strike 2** (and other games that block RTSS's own frame counter): the big FPS number was empty. It now falls back to PresentMon automatically, and PresentMon follows the foreground game (`PM_ProcessId=1`), so 1% Low, frametime and the graph work there too.
- Russian overlay: "макс." in the frametime line was shown with a capital letter.

## [0.2.0-beta] - 2026-11-03

### Added
- **Russian version of the overlay**, chosen in the installer. It shares one layout, one set of sensors and one design with the English version (both come from the same generator). Russian words are drawn as images, because RTSS cannot draw Cyrillic text (see [how it works](docs/how-it-works.md#languages)).
- Hardware names (GPU, CPU, RAM size) now have their own line instead of sharing a line with the header.
- Troubleshooting section in the README, including the "RivaTuner64.sys" error caused by installing the old RivaTuner v2.24 instead of RTSS.

### Changed
- The installer window no longer lingers: the launcher window closes right after the administrator prompt, and the install window closes by itself after a few seconds.
- Installing over a previous version simply replaces the files.
- `tools/make_overlay.py --all` also writes the Russian `*_ru.template` files; new `tools/TextSprites.ps1` turns them into finished overlays.

### Fixed
- Install on a fresh RTSS failed with "file HotkeyHandler.cfg not found". Missing RTSS settings files are now created (and removed again by `uninstall.cmd`).

## [0.1.0-beta] - 2026-11-01

First public beta.

### Added
- RTSS OverlayEditor layout with GPU, CPU and RAM sensors, frametime graph, FPS and 1% Low.
- Frame generation aware FPS: shows `displayed (real)` only when frame generation is detected.
- Frametime graph based on frames that actually reached the screen (PresentMon `msBetweenDisplayChange`), smooth scrolling with a 3 s display delay.
- Presets for 1080p, 1440p and 4K, plus debug variants for bug reports.
- `install.cmd` / `uninstall.cmd`: one-click install with resolution detection, OSD hotkey (Ctrl+Shift+F10 by default) and backup/restore of RTSS settings. All three presets are installed, so the resolution can be changed later in RTSS or by running the installer again.
- Generator script (`tools/make_overlay.py`) - the single source of truth for all layouts.

### Known limitations
- Tested on one PC (RTX 5070 Ti + Ryzen AI 9 HX 370, RTSS 7.3.5) and mainly in GTA V Enhanced.
- Counter-Strike 2 and games with strict anti-cheat may block the RTSS overlay.
