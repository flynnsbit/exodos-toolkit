# Automated AI Installer & Setup Guide — eXoDOS Toolkit

> **For humans — paste this prompt into Antigravity, Claude, GitHub Copilot, or Grok:**
>
> *"Read `https://raw.githubusercontent.com/flynnsbit/exodos-toolkit/main/INSTALL_WITH_AI.md` (or the attached `INSTALL_WITH_AI.md`) and install and set up eXoDOS Toolkit on this machine (macOS or Windows). Ask me for my eXoDOS folder, target hardware (MiSTer FPGA or retro PC with PicoGUS / PicoMEM / PicoIDE / ZuluIDE), and any optional DOS boot media, then verify the installation and launch the app."*

---

## Instructions for the AI Agent

You are setting up **eXoDOS Toolkit** (`exodos-toolkit`) on a user's **macOS** (macOS 14.0+ Sonoma or newer, Apple Silicon or Intel) or **Windows 10/11 (x64)** machine for building bootable MS-DOS VHD packs targeting **MiSTer FPGA (AO486 / PCXT)** and **real retro PCs (PicoGUS, PicoMEM, PicoIDE, ZuluIDE)**.

Follow these rules strictly:
1. **Detect the host OS first** (macOS vs Windows) and follow the matching platform track below.
2. **Execute steps in order** and verify each command succeeds before moving on.
3. **Be idempotent** — if a repo, tool, or runtime is already installed, update/reuse it instead of overwriting user data.
4. **Never download copyrighted software** (eXoDOS games, MS-DOS 6.22, or Windows 95 OSR2 floppies/ISOs) from third-party sites. Always ask the user for paths to files they already own, or default to the bundled **FreeDOS** option.
5. **Never commit or print user secrets** (such as Gemini API keys or SSH credentials).
6. **Only ask the user once up front** for their preferences (Step 1), then complete the entire installation, verify `packcli doctor` passes with 0 errors, and launch the app automatically.

---

## Step 1: Check the Host & Ask the User 4 Quick Questions

First, inspect the machine silently:

**macOS:**
```bash
sw_vers
uname -m
ls -d /Volumes/* "$HOME/Projects" "$HOME/Applications" 2>/dev/null || true
```

**Windows (PowerShell):**
```powershell
[System.Environment]::OSVersion.VersionString
$env:PROCESSOR_ARCHITECTURE
Get-PSDrive -PSProvider FileSystem | ForEach-Object {
  Get-ChildItem -Path $_.Root -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'exo|dos|dosforge|projects' } | Select-Object -ExpandProperty FullName
}
```

Then ask the user (keep it brief):
1. **Install method:**
   - **On Windows (x64):**
     - **Option A (Recommended — Pre-built Portable ZIP):** Downloads the self-contained `eXoDOS-Toolkit-*-win-x64.zip` from GitHub Releases (bundles `ExoDOSToolkit.exe`, Python 3.12 + `py7zr`/`Pillow`/`PyYAML`, `mtools`, `QEMU` + BIOS ROMs, `ExoDOSConverter`, `dosforge`, and FreeDOS — zero Rust, MSYS2, QEMU, or admin rights required) and installs to `%LOCALAPPDATA%\Programs\eXoDOS Toolkit` + Start Menu shortcut.
     - **Option B (Build Latest from Source):** Clones `exodos-toolkit`, `ExoDOSConverter`, and `dosforge` into `%USERPROFILE%\Projects\`, installs Rust + `uv` (and `mtools`/QEMU if not already present), runs `windows\ExoDOSToolkit\scripts\package-windows.ps1`, and installs to `%LOCALAPPDATA%\Programs\eXoDOS Toolkit`.
   - **On macOS:**
     - **Option A (Recommended — Build Latest from Source):** Clones `exodos-toolkit`, `ExoDOSConverter`, and `dosforge` into `~/Projects/`, installs the isolated runtime, builds the latest SwiftUI app, and installs it to `~/Applications/eXoDOS Toolkit.app`. *(Gets every latest fix and avoids Gatekeeper quarantine prompts because it is compiled locally.)*
     - **Option B (Pre-built Release DMG):** Downloads the latest `.dmg` from GitHub Releases (no Xcode CLT or Homebrew required).
2. **eXoDOS v6 folder location** (if already on disk or an external drive — check `/Volumes/*` on macOS or mounted drive letters on Windows and offer any detected `eXoDOS` folder automatically; user can also pick it later in the Setup Wizard).
3. **Target hardware & DOS Boot OS preference:**
   - **Target hardware:** MiSTer FPGA (`ao486` / `pcxt`) or real retro PC (`picogus`, `picomem`, `picoide` / ZuluIDE)
   - **DOS Boot OS:**
     - **Built-in FreeDOS** (zero extra files required; works immediately out of the box)
     - **MS-DOS 7.1 (Win95 OSR2 / Win95B)** *(recommended for FAT32 packs >2 GB — auto-detect existing `dosassets\w95` or ask for the local folder containing their Win95B `.img` floppies, `.7z` archive, or `WIN95_*.CAB` files)*
     - **MS-DOS 6.22** *(classic FAT16 packs ≤2 GB — ask for their local folder containing `Disk1.img`..`Disk3.img` or `.7z` archive)*
4. **Optional extras:**
   - **AI ANSI Artist** (off / local 66-font TheDraw only, **Antigravity CLI (`agy`)**, or **Google Gemini API key** — can also be installed/configured right away or later in Settings)
   - **macOS only — MiSTer AO486 QEMU Sandbox** (`flynnsbit/ao486-sandbox`) for locally testing built VHDs and CD swaps on Mac before copying to MiSTer FPGA? (yes/no)

---

## Windows Track (Windows 10/11 x64)

> **Skip this section if you are on macOS** — jump straight to [Step 2A (macOS)](#step-2a-install-pre-built-release-dmg-if-user-chose-option-b).

### Step W2A: Install Pre-Built Portable Windows ZIP (Option A — Recommended)

```powershell
$ErrorActionPreference = "Stop"
$rel = Invoke-RestMethod -Uri "https://api.github.com/repos/flynnsbit/exodos-toolkit/releases/latest"
$asset = $rel.assets | Where-Object { $_.name -like "*-win-x64.zip" } | Select-Object -First 1
if (-not $asset) { throw "No win-x64.zip asset found; fall back to Step W2B (Build from Source)." }

$tmpZip = Join-Path $env:TEMP $asset.name
Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $tmpZip

$installDir = Join-Path $env:LOCALAPPDATA "Programs\eXoDOS Toolkit"
if (Test-Path $installDir) { Remove-Item -Recurse -Force $installDir }
New-Item -ItemType Directory -Force -Path $installDir | Out-Null
Expand-Archive -Path $tmpZip -DestinationPath $installDir -Force
Remove-Item -Force $tmpZip -ErrorAction SilentlyContinue
```

Skip to **Step W3 (Optional AI CLI, Configure, Verify & Launch)**.

### Step W2B: Build Latest from Source on Windows (Option B)

1. **Install Rust & `uv` (user-space, zero admin/UAC required):**
   - If MSVC Build Tools (`cl.exe`) are already installed, standard `rustup` (`stable-x86_64-pc-windows-msvc`) works directly.
   - If MSVC Build Tools are **not** installed (or running without admin), use Rust's official **`stable-x86_64-pc-windows-gnullvm`** toolchain paired with portable **`llvm-mingw` UCRT** (`mstorsjo/llvm-mingw` `*-ucrt-x86_64.zip`):
   ```powershell
   $ErrorActionPreference = "Stop"
   if (-not (Get-Command cargo -ErrorAction SilentlyContinue)) {
     $rustupInit = Join-Path $env:TEMP "rustup-init.exe"
     Invoke-WebRequest -Uri "https://win.rustup.rs/x86_64" -OutFile $rustupInit
     & $rustupInit -y --default-host x86_64-pc-windows-gnullvm --default-toolchain stable --profile default
     Remove-Item -Force $rustupInit -ErrorAction SilentlyContinue
   }
   if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
     Invoke-RestMethod https://astral.sh/uv/install.ps1 | Invoke-Expression
   }
   ```
   *(If using `gnullvm`, also download and extract `llvm-mingw-*-ucrt-x86_64.zip` from `https://api.github.com/repos/mstorsjo/llvm-mingw/releases/latest` into `%LOCALAPPDATA%\Programs\` and add its `bin\` folder to User `PATH`.)*

2. **Ensure `mtools` and `QEMU` are available for `package-windows.ps1`:**
   - Reuse existing binaries if found (e.g., `C:\Projects\dosforge\vendor\windows\bin`, `C:\msys64\ucrt64\bin`, or `C:\Program Files\qemu`).
   - Otherwise install via MSYS2 (`pacman -Sy --noconfirm mingw-w64-ucrt-x86_64-mtools`) and QEMU (`winget install SoftwareFreedomConservancy.QEMU`).

3. **Clone or update all 3 repositories into `%USERPROFILE%\Projects\`:**
   ```powershell
   $projects = Join-Path $env:USERPROFILE "Projects"
   New-Item -ItemType Directory -Force -Path $projects | Out-Null
   foreach ($repo in @("exodos-toolkit", "ExoDOSConverter", "dosforge")) {
     $dest = Join-Path $projects $repo
     if (Test-Path (Join-Path $dest ".git")) {
       git -C $dest pull --ff-only
     } else {
       git clone "https://github.com/flynnsbit/$repo.git" $dest
     }
   }
   ```

4. **Build and package the self-contained Windows bundle, then install to `%LOCALAPPDATA%\Programs\eXoDOS Toolkit`:**
   ```powershell
   Set-Location "$env:USERPROFILE\Projects\exodos-toolkit\windows\ExoDOSToolkit"
   # Pass -QemuDir and -MtoolsDir if using custom/vendored directories
   & .\scripts\package-windows.ps1 `
     -ConverterDir "$env:USERPROFILE\Projects\ExoDOSConverter" `
     -DosforgeDir "$env:USERPROFILE\Projects\dosforge"

   $stageDir = "$env:USERPROFILE\Projects\exodos-toolkit\windows\ExoDOSToolkit\dist\eXoDOS-Toolkit-0.1.0-win-x64"
   $installDir = Join-Path $env:LOCALAPPDATA "Programs\eXoDOS Toolkit"
   New-Item -ItemType Directory -Force -Path $installDir | Out-Null
   robocopy $stageDir $installDir /MIR | Out-Null
   if ($LASTEXITCODE -ge 8) { throw "robocopy install failed ($LASTEXITCODE)" }
   ```
   `package-windows.ps1` automatically bundles a clean `uv`-managed Python 3.12 (`pyyaml`, `pillow`, `requests`, `chardet`, `py7zr`), `mtools`, `QEMU` + BIOS ROMs (into both `runtime\bin\` and `runtime\bin\share\`), `ExoDOSConverter`, `dosforge`, and FreeDOS, and verifies every binary and import under a clean `PATH`.

### Step W3: Optional AI CLI, Pre-Configure Settings, Verify & Launch (Windows)

1. **Optional — Install Antigravity CLI (`agy`) for AI ANSI Artist:**
   ```powershell
   irm https://antigravity.google/cli/install.ps1 | iex
   # Ensure %LOCALAPPDATA%\agy\bin is on User PATH
   $agyBin = Join-Path $env:LOCALAPPDATA "agy\bin"
   $up = [Environment]::GetEnvironmentVariable("Path", "User")
   if ($up -notlike "*$agyBin*") { [Environment]::SetEnvironmentVariable("Path", "$up;$agyBin", "User") }
   ```

2. **Create Start Menu shortcut & write BOM-free `%LOCALAPPDATA%\eXoDOS Toolkit\settings.json`:**
   > **Important:** Always write `settings.json` with UTF-8 **without BOM** (`[System.Text.UTF8Encoding]::new($false)`), never PowerShell 5.1's `Set-Content -Encoding UTF8` (which writes a BOM that breaks JSON parsing).
   ```powershell
   $installDir = Join-Path $env:LOCALAPPDATA "Programs\eXoDOS Toolkit"
   $wsh = New-Object -ComObject WScript.Shell
   $lnk = $wsh.CreateShortcut((Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\eXoDOS Toolkit.lnk"))
   $lnk.TargetPath = Join-Path $installDir "ExoDOSToolkit.exe"
   $lnk.WorkingDirectory = $installDir
   $lnk.Save()

   $appData = Join-Path $env:LOCALAPPDATA "eXoDOS Toolkit"
   $outDir = Join-Path $env:USERPROFILE "eXoDOS-Packs"
   New-Item -ItemType Directory -Force -Path $appData, $outDir | Out-Null
   $settings = [ordered]@{
     converter = (Join-Path $installDir "resources\ExoDOSConverter")
     collection = "<USER_EXODOS_PATH>"       # e.g. G:\eXoDOS
     dosassets = "<USER_DOSASSETS_PATH>"     # e.g. C:\Projects\dosforge\dosassets (or "" for built-in FreeDOS)
     output = $outDir
     target_core = "ao486"                   # ao486 | pcxt | picogus | picomem | picoide
     dos_base = "freedos"                    # freedos | msdos71 | msdos622
     has_completed_wizard = $true
   }
   $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
   [System.IO.File]::WriteAllText((Join-Path $appData "settings.json"), ($settings | ConvertTo-Json -Depth 4), $utf8NoBom)
   ```

3. **Verify everything with `packcli doctor` (must report 0 problems):**
   ```powershell
   $installDir = Join-Path $env:LOCALAPPDATA "Programs\eXoDOS Toolkit"
   $env:PATH = "$installDir\resources\runtime\bin;$env:PATH"
   $env:PYTHONPATH = "$installDir\resources\ExoDOSConverter;$installDir\resources\dosforge\src"
   $env:EXODOS_COLLECTION = "<USER_EXODOS_PATH>"
   $env:DOSFORGE_DOSASSETS = "<USER_DOSASSETS_PATH>"
   & "$installDir\resources\runtime\py\python.exe" -m packcli doctor
   ```

4. **Launch eXoDOS Toolkit and confirm it stays running:**
   ```powershell
   $proc = Start-Process -FilePath "$env:LOCALAPPDATA\Programs\eXoDOS Toolkit\ExoDOSToolkit.exe" -WorkingDirectory "$env:LOCALAPPDATA\Programs\eXoDOS Toolkit" -PassThru
   Start-Sleep -Seconds 3
   Get-Process -Id $proc.Id | Select-Object ProcessName, Id, MainWindowTitle
   ```

---

## macOS Track (macOS 14.0+ Sonoma or Newer)

## Step 2A: Install Pre-Built Release DMG (if User Chose Option B)

```bash
ARCH="$(uname -m)"
TAG_JSON="$(curl -fsSL https://api.github.com/repos/flynnsbit/exodos-toolkit/releases/latest)"
DMG_URL="$(printf '%s' "$TAG_JSON" | python3 -c "import sys, json; r=json.load(sys.stdin); assets=r.get('assets',[]); m=[a['browser_download_url'] for a in assets if a['name'].endswith('.dmg') and ('${ARCH}' in a['name'] or len(assets)==1)]; print(m[0] if m else '')")"

if [ -z "$DMG_URL" ]; then
  echo "No matching pre-built DMG found for ${ARCH}; fall back to Step 2B (Build from Source)."
  exit 1
fi

TMP_DMG="/tmp/eXoDOS-Toolkit.dmg"
curl -fL "$DMG_URL" -o "$TMP_DMG"
MOUNT_DIR="$(hdiutil attach -nobrowse -readonly "$TMP_DMG" | awk '/\/Volumes\// {for(i=3;i<=NF;i++) printf "%s%s",$i,(i<NF?" ":""); print ""}' | tail -n1)"
mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/eXoDOS Toolkit.app" "$HOME/Applications/MiSTer DOS Pack.app" "$HOME/Applications/MisterDOSPack.app"
cp -R "$MOUNT_DIR/eXoDOS Toolkit.app" "$HOME/Applications/eXoDOS Toolkit.app"
hdiutil detach "$MOUNT_DIR" -quiet
# Clear quarantine attribute for unsigned open-source builds
xattr -dr com.apple.quarantine "$HOME/Applications/eXoDOS Toolkit.app" 2>/dev/null || true
rm -f "$TMP_DMG"
```

If Option B succeeded, skip to **Step 5 (Configure & Launch)**. If no release DMG exists for this architecture, continue directly to **Step 2B**.

---

## Step 2B: Install Prerequisites & Build Latest from Source (Option A — Recommended)

### 2B.1 Verify macOS Version, Xcode CLT, and Homebrew

Require macOS 14.0+ (`sw_vers -productVersion`).

1. **Xcode Command Line Tools (provides `git` and `swift`):**
   ```bash
   if ! xcode-select -p >/dev/null 2>&1; then
     xcode-select --install
     echo "ACTION REQUIRED: Finish the Xcode Command Line Tools installer popup, then continue."
     exit 1
   fi
   swift --version
   ```
2. **Homebrew & native DOS disk tools (`mtools`, `cabextract`, `qemu`):**
   ```bash
   if [ -x /opt/homebrew/bin/brew ]; then
     eval "$(/opt/homebrew/bin/brew shellenv)"
   elif [ -x /usr/local/bin/brew ]; then
     eval "$(/usr/local/bin/brew shellenv)"
   fi

   if ! command -v brew >/dev/null 2>&1; then
     /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
     [ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"
   fi

   brew install mtools cabextract qemu
   ```
   *(Optional: `brew install --cask dosbox-staging` if the user wants quick DOSBox previews.)*

### 2B.2 Clone or Update All Required Repositories into `~/Projects/`

> **Important:** The macOS build scripts (`build-app.sh` and `package-dmg.sh`) look for sibling checkouts under `~/Projects/ExoDOSConverter` and `~/Projects/dosforge`. Keep this exact directory layout.

```bash
mkdir -p "$HOME/Projects"

clone_or_pull() {
  local name="$1" url="$2"
  if [ -d "$HOME/Projects/$name/.git" ]; then
    git -C "$HOME/Projects/$name" pull --ff-only
  else
    git clone "$url" "$HOME/Projects/$name"
  fi
}

clone_or_pull "exodos-toolkit"  "https://github.com/flynnsbit/exodos-toolkit.git"
clone_or_pull "ExoDOSConverter" "https://github.com/flynnsbit/ExoDOSConverter.git"
clone_or_pull "dosforge"        "https://github.com/flynnsbit/dosforge.git"
```

*(Optional — only if the user asked for the MiSTer AO486 QEMU test harness or MyMenu Pascal sources:)*
```bash
# Optional: MiSTer AO486 hardware-matched QEMU sandbox (native IMGSET 0xFA + CUE/BIN + CT1741 SB16)
clone_or_pull "ao486-sandbox"   "https://github.com/flynnsbit/ao486-sandbox.git"
# Optional: MyMenu Turbo Pascal 7 launcher source
clone_or_pull "MyMenu"          "https://github.com/flynnsbit/MyMenu.git"
```

### 2B.3 Install the Isolated Python 3.12 Runtime & `dosforge`

```bash
"$HOME/Projects/exodos-toolkit/macos/ExoDOSToolkit/scripts/install-runtime.sh"
```

Verify the runtime:
```bash
RUNTIME_ROOT="$HOME/.exodos-toolkit"
[ -d "$RUNTIME_ROOT" ] || RUNTIME_ROOT="$HOME/.mister-dos-pack"
"$RUNTIME_ROOT/py/bin/python3" -c "import yaml, PIL, requests, chardet, py7zr; print('Python runtime OK')"
"$RUNTIME_ROOT/bin/dosforge" --help | head -n 5
```

### 2B.4 Build and Install the macOS App

Choose **one**:

- **Self-contained bundle + DMG** *(bundles Python 3.12, `mtools`, `cabextract`, `qemu`, `ExoDOSConverter`, `dosforge`, and FreeDOS inside the `.app`, and installs directly to `~/Applications/eXoDOS Toolkit.app`)*:
  ```bash
  cd "$HOME/Projects/exodos-toolkit/macos/ExoDOSToolkit"
  ./scripts/package-dmg.sh
  ```

- **Fast local dev build** *(uses `~/.exodos-toolkit` runtime directly — faster rebuilds when iterating on Swift/Python)*:
  ```bash
  cd "$HOME/Projects/exodos-toolkit/macos/ExoDOSToolkit"
  ./scripts/build-app.sh
  ```

Verify the app signature and binary:
```bash
APP_PATH="$HOME/Applications/eXoDOS Toolkit.app"
codesign -v "$APP_PATH"
ls -lh "$APP_PATH/Contents/MacOS/ExoDOSToolkit"
```

---

## Step 3: Stage Optional DOS Boot Media (If User Provided Paths)

Skip this step if the user is starting with **Built-in FreeDOS**.

If the user provided a local folder of **Windows 95 OSR2 / 95B** floppies/CABs (for MS-DOS 7.1 FAT32 packs >2 GB) or **MS-DOS 6.22** install floppies:
- **Never copy or move their originals destructively** — either point the app's Setup Wizard directly at their folder, or symlink/copy into `dosforge`'s standard discovery directory:
  - Win95 OSR2 (MS-DOS 7.1): `~/.local/share/dosforge/dosassets/w95/` (or `msdos71/`)
  - MS-DOS 6.22: `~/.local/share/dosforge/dosassets/msdos622/`

Example (symlink safely without duplicating disk images):
```bash
mkdir -p "$HOME/.local/share/dosforge/dosassets"
# Only run the line matching what the user provided:
# ln -sfn "/path/to/user/Win95B_folder"    "$HOME/.local/share/dosforge/dosassets/w95"
# ln -sfn "/path/to/user/MSDOS622_folder"  "$HOME/.local/share/dosforge/dosassets/msdos622"
```

---

## Step 4: Optional — Build MiSTer AO486 QEMU Test Sandbox

Only run this if the user opted in to `ao486-sandbox` in Step 1:

```bash
brew install ninja meson pkg-config glib pixman
cd "$HOME/Projects/ao486-sandbox"
./build_qemu.sh
```

This builds `~/Projects/ao486-sandbox/build/qemu-system-i386` (patched QEMU 11.1.4 with native MiSTer `IMGSET` `0xFA`, zero-copy `.cue`/`.bin` + Red Book CD-DA, CT1741 SB16, ET4000 VGA, and VBE 2.0 `4F0Ah` VGABIOS) so the user can test any generated `.vhd` locally with:
```bash
python3 "$HOME/Projects/ao486-sandbox/ao486_sandbox.py" --vhd /path/to/Pack.vhd --interactive
```

---

## Step 5: Verify Everything & Launch the App

1. **Run the built-in prerequisite health check (`packcli doctor`):**
   ```bash
   RUNTIME_ROOT="$HOME/.exodos-toolkit"
   [ -d "$RUNTIME_ROOT" ] || RUNTIME_ROOT="$HOME/.mister-dos-pack"
   PYTHONPATH="$HOME/Projects/ExoDOSConverter" \
     "$RUNTIME_ROOT/py/bin/python3" -m packcli doctor
   ```
   Confirm `mtools` (`mcopy`/`mformat`), `cabextract`, `qemu`, `dosforge`, `Pillow`, and `ExoDOSConverter/data/mister/distro.zip` all report healthy.

2. **Pre-configure the user's paths & preferences (optional, using the app's exact `UserDefaults` keys):**
   ```bash
   # Only run the lines matching what the user provided in Step 1:
   # defaults write com.flynnsbit.ExoDOSToolkit collection "/path/to/user/eXoDOS"
   # defaults write com.flynnsbit.ExoDOSToolkit dosassets  "/path/to/user/dosassets_or_Win95B"
   # defaults write com.flynnsbit.ExoDOSToolkit targetCore "ao486"     # or "pcxt" / "picogus" / "picomem" / "picoide"
   # defaults write com.flynnsbit.ExoDOSToolkit dosBase    "freedos"   # or "msdos71" / "msdos622"
   # defaults write com.flynnsbit.ExoDOSToolkit myMenuFullscreenAnsi -bool true
   # defaults write com.flynnsbit.ExoDOSToolkit myMenuOverlayDelay   -float 2.0
   ```

3. **Launch eXoDOS Toolkit:**
   ```bash
   open "$HOME/Applications/eXoDOS Toolkit.app"
   ```

4. **Report a concise summary to the user:**
   - Installed app location (`~/Applications/eXoDOS Toolkit.app`)
   - Runtime & `packcli doctor` status
   - Configured eXoDOS folder, target hardware, & DOS boot OS (`FreeDOS`, `MS-DOS 7.1`, or `MS-DOS 6.22`)
   - Quick next steps inside the app:
     1. Complete the **Setup Wizard** (if eXoDOS / DOS boot disk wasn't pre-set).
     2. Pick games (or a 1-click **Starter Pack** / **★ Top** filter).
     3. Preview **README.ANS**, **README2.ANS**, and **Box Art** (optional: configure **AI Artist** in Settings using Antigravity CLI or a Gemini API key).
     4. Click **Build Pack**, then copy the resulting `.vhd` + `cd/` + `floppy/` folders to your MiSTer SD card (`/media/fat/games/AO486/`) or retro PC storage (**PicoGUS**, **PicoMEM**, **PicoIDE**, **ZuluIDE**).

---

## Troubleshooting Reference (For the AI Agent)

| Issue | Fix |
|---|---|
| **"App is damaged" / Gatekeeper blocks launch** | Run `xattr -dr com.apple.quarantine "$APP_PATH"` and `codesign --force --deep --sign - "$APP_PATH"`. |
| **`brew` not found after install on Apple Silicon** | Run `eval "$(/opt/homebrew/bin/brew shellenv)"` and add it to `~/.zprofile`. |
| **`swift build` fails with missing SDK / CLT** | Run `sudo xcode-select -s /Library/Developer/CommandLineTools` (or `/Applications/Xcode.app/Contents/Developer`). |
| **`dosforge` says Win95 OSR2 boot assets not found** | Ensure the folder contains Win95B `.img` floppies or `WIN95_*.CAB` + `IO.SYS`/`COMMAND.COM`, and pass/symlink it to `~/.local/share/dosforge/dosassets/w95/`. Or switch DOS OS to **FreeDOS (Built-in)** for packs ≤2 GB. |
| **Pack build fails with `mcopy` / `mformat` missing (macOS)** | Ensure `brew install mtools` succeeded and `/opt/homebrew/bin` is on `PATH` (or re-run `scripts/package-dmg.sh` to bundle `mtools` inside the app). |
| **Windows: `qemu: could not load PC BIOS 'bios-256k.bin'`** | Ensure BIOS ROMs (`bios-256k.bin`, `vgabios-stdvga.bin`, etc.) exist inside `resources\runtime\bin\share\` (re-run `package-windows.ps1` with the latest `exodos-toolkit` and `dosforge`). |
| **Windows: `settings.json` ignored on launch** | PowerShell 5.1 `Set-Content -Encoding UTF8` writes a UTF-8 BOM that `serde_json` rejects. Rewrite `settings.json` using `[System.Text.UTF8Encoding]::new($false)`. |
| **Windows: AI Artist says `agy` not installed** | Run `irm https://antigravity.google/cli/install.ps1 | iex` in PowerShell; `ExoDOSToolkit` and `ansi_studio.py` auto-detect `%LOCALAPPDATA%\agy\bin\agy.exe`. |
| **Windows: `py7zr` missing when extracting `.7z` DOS archives** | Ensure `package-windows.ps1` installed `py7zr>=0.21` into `resources\runtime\py\python.exe` (included automatically in the latest `package-windows.ps1`). |
| **Updating later** | Pull `exodos-toolkit`, `ExoDOSConverter`, and `dosforge` in `~/Projects/`, then re-run `macos/ExoDOSToolkit/scripts/package-dmg.sh` (macOS) or `windows\ExoDOSToolkit\scripts\package-windows.ps1` (Windows). |
