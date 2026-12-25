# eXoDOS Toolkit

Turn your [eXoDOS v6](https://www.retro-exo.com) collection (7,600+ MS-DOS games) and **eXoWin3x** collection (1,138+ Windows 3.1 games) into plug-and-play **bootable VHD packs** OR curated **MiSTer Direct-ZIP SD cards** for **MiSTer FPGA (`eXoDOS` / `eXoWin3x` / `Z486` / `AO486` / `PCXT`)** and **real retro PCs (PicoGUS, PicoMEM, PicoIDE, ZuluIDE)** — complete with authentic 1990s **MyMenu** launchers, sound-card menus, sidecar CD/floppy mounting, live **1990s TheDraw (`.TDF`) + AI ANSI Art** previews, and zero-conversion untouched `.zip` SD curation.

## Quickstart (macOS Native App)

> **Want an AI assistant to install & set up everything automatically?**
> Hand **[INSTALL_WITH_AI.md](./INSTALL_WITH_AI.md)** to **Antigravity**, **Claude**, **GitHub Copilot**, or **Grok** — it walks the agent step-by-step through checking prerequisites, cloning all repos, building/installing the app, verifying the runtime, and launching the Setup Wizard.

1. **Install**: Download the self-contained macOS `.dmg` from [Releases](https://github.com/flynnsbit/exodos-toolkit/releases) and drag **eXoDOS Toolkit.app** to **Applications** *(zero Homebrew or admin password required — Python 3.12, `mtools`, `cabextract`, `qemu`, `Pillow`, and FreeDOS are built in)*.
   - *First-time launch on an unsigned build:* Right-click the app → **Open** (or run `xattr -cr "/Applications/eXoDOS Toolkit.app"` once).
2. **Guided Setup Wizard**: Opens automatically on first launch:
   - Choose your target hardware (**MiSTer AO486 / PCXT**, **PicoGUS**, **PicoMEM**, or **PicoIDE / ZuluIDE**).
   - Auto-detects mounted **eXoDOS** external drives and **Win95 OSR2** boot disks.
   - Start immediately with **FreeDOS (Built-in)**, or select **MS-DOS 7.1 (Win95 OSR2)** for >2 GB FAT32 packs, or **MS-DOS 6.22** for classic FAT16 builds.
3. **Pick Games & Preview (eXoDOS or eXoWin3x)**:
   - Toggle between **eXoDOS** (7,633 MS-DOS titles) and **eXoWin3x** (1,138 Windows 3.1 titles for MiSTer `eXoWin3x` / `z486` S3 Accelerated core) directly in the sidebar.
   - Filter by **★ Top** (*Favorites*, *Community Top 300/500*, *Top 100/300 Verified*, *MT-32*, *Sound Canvas*, *GUS*, *3dfx*, *Quality Freeware*), **Genres**, **Years**, and **CD-ROM** — or click a **1-click Starter Pack**.
   - Inspect live **README.ANS**, **README2.ANS**, and original **Box Art** inline, or click **AI Artist** for box-art-guided 1990s VGA ANSI posters.
4. **Build a Bootable VHD OR Export a Curated MiSTer Direct-ZIP SD Card**:
   - **Bootable VHD mode:** Click **Build Pack** — eXoDOS packs boot straight into a single game or **MyMenu** for multi-game packs; **eXoWin3x** packs build a FAT32 MS-DOS 7.1 (`W3XSTART`-patched) + unified Windows 3.1 (`S3VSND.DRV` + `SB16` + per-game `_WININI` isolation) VHD with optional streaming FAT32 sizing (4–24 GB) and resume support.
   - **MiSTer Direct-ZIP SD mode (No `Boot.img` or PC conversion required!):** Switch **Output format** to **MiSTer Direct-ZIP SD** to curate any subset of untouched **eXoDOS** or **eXoWin3x** `.zip` archives + their `!dos` / `!win3x` `dosbox.conf` configs straight onto a 128–512 GB MiSTer SD card (with live archive size + cache headroom estimator, incremental skip-existing updates, optional mirror prune, and safe `.bak`-backed `downloader.ini` & `MiSTer.ini` setup for [`z486_MiSTer`](https://github.com/flynnsbit/z486_MiSTer) + `MiSTer_exo`).
   - Click **Copy to SD / Device…** to copy the `.vhd` + sidecar `cd/` & `floppy/` folders (or Direct-ZIP SD overlay) to your MiSTer SD card (`/media/fat/games/AO486/` or `/media/fat/games/Z486/`) or retro PC storage (**PicoGUS**, **PicoMEM**, **PicoIDE**, **ZuluIDE**).

## Repository Layout

| Component | Purpose |
| :--- | :--- |
| **[macos/ExoDOSToolkit](./macos/ExoDOSToolkit)** | Native SwiftUI macOS app (**eXoDOS Toolkit.app**) + self-contained DMG packager (`scripts/package-dmg.sh`). |
| **[windows/ExoDOSToolkit](./windows/ExoDOSToolkit)** | Pure native Rust (`eframe`/`egui`, zero Tauri/WebView) Windows app styled to match the macOS app + self-contained ZIP packager (`scripts/package-windows.ps1`) + automated GitHub Actions Windows build. |
| **[ExoDOSConverter](https://github.com/flynnsbit/ExoDOSConverter)** | Core conversion engine (`packcli`), DOS BAT/CD/floppy/audio rewriter for MiSTer & retro PC hardware, `ansi_studio.py` (66 TheDraw `.TDF` fonts + box-art logo matching + AI ANSI mastering), and catalog metadata generator. |
| **[dosforge](https://github.com/flynnsbit/dosforge)** | Cross-platform VHD builder supporting MS-DOS 7.1 (FAT32), FreeDOS, and MS-DOS 6.22 (FAT16) on Windows, macOS, and Linux. |
| **[baseline/packlists](./baseline/packlists)** | Curated `Top300Games-v6.lst` packlist and automated validation baselines. |

## Building from Source

### macOS (SwiftUI)
```bash
cd macos/ExoDOSToolkit
./scripts/package-dmg.sh
```
Produces a self-contained drag-to-Applications `.dmg` under `macos/ExoDOSToolkit/dist/`.

### Windows (Pure Native Rust — Zero Tauri/WebView)
```powershell
cd windows\ExoDOSToolkit
.\scripts\package-windows.ps1
```
Produces a self-contained portable `eXoDOS-Toolkit-0.2.0-win-x64.zip` (bundling `ExoDOSToolkit.exe`, Python 3.12, `mtools`, `qemu`, `ExoDOSConverter`, `dosforge`, and FreeDOS) under `windows\ExoDOSToolkit\dist\`. A ready-to-enable GitHub Actions `windows-latest` workflow template is included at `windows/ExoDOSToolkit/scripts/github-workflow-build-windows.yml`.
