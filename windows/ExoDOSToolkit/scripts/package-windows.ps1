<#
.SYNOPSIS
  Build a self-contained Windows x64 portable package for eXoDOS Toolkit
  (zero Python/MSYS2/QEMU install required for end users).

.DESCRIPTION
  Produces dist\eXoDOS-Toolkit-<version>-win-x64\ and dist\eXoDOS-Toolkit-<version>-win-x64.zip
  containing:
    - ExoDOSToolkit.exe (pure native Rust GUI — zero Tauri/WebView)
    - resources\ExoDOSConverter\
    - resources\dosforge\src\
    - resources\dosassets\freedos\
    - resources\runtime\py\ (relocatable Python 3.12 + pyyaml, pillow, requests, chardet)
    - resources\runtime\bin\ (mtools, qemu-img, qemu-system-i386 + DLLs + x86 BIOS ROMs)
#>
[CmdletBinding()]
param(
    [string]$Version = "0.2.0",
    [string]$ConverterDir = "$HOME\Projects\ExoDOSConverter",
    [string]$DosforgeDir = "$HOME\Projects\dosforge",
    [string]$QemuDir = "C:\Program Files\qemu",
    [string]$MtoolsDir = ""
)

$ErrorActionPreference = "Stop"
$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Set-Location $Root

$DistDir = Join-Path $Root "dist"
$StageDir = Join-Path $DistDir "eXoDOS-Toolkit-$Version-win-x64"
$ResDir = Join-Path $StageDir "resources"
$RuntimeBin = Join-Path $ResDir "runtime\bin"
$RuntimePy = Join-Path $ResDir "runtime\py"
$ZipPath = Join-Path $DistDir "eXoDOS-Toolkit-$Version-win-x64.zip"

Write-Host "==> Building native Rust ExoDOSToolkit.exe (x86_64 release)..."
cargo build --release

if (Test-Path $StageDir) { Remove-Item -Recurse -Force $StageDir }
New-Item -ItemType Directory -Force -Path $RuntimeBin, $RuntimePy | Out-Null

Copy-Item (Join-Path $Root "target\release\ExoDOSToolkit.exe") (Join-Path $StageDir "ExoDOSToolkit.exe")

Write-Host "==> Bundling ExoDOSConverter, dosforge, and FreeDOS..."
$ConvDest = Join-Path $ResDir "ExoDOSConverter"
$DosforgeDest = Join-Path $ResDir "dosforge\src"
New-Item -ItemType Directory -Force -Path $ConvDest, $DosforgeDest | Out-Null

robocopy $ConverterDir $ConvDest /MIR /XD .git .venv __pycache__ .pytest_cache out .grok /XF *.pyc | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy ExoDOSConverter failed ($LASTEXITCODE)" }

robocopy (Join-Path $DosforgeDir "src") $DosforgeDest /MIR /XD __pycache__ /XF *.pyc | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy dosforge failed ($LASTEXITCODE)" }

$FreedosSrc = Join-Path $DosforgeDir "dosassets\freedos"
if (Test-Path $FreedosSrc) {
    $FreedosDest = Join-Path $ResDir "dosassets\freedos"
    New-Item -ItemType Directory -Force -Path $FreedosDest | Out-Null
    robocopy $FreedosSrc $FreedosDest /MIR | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy freedos failed ($LASTEXITCODE)" }
}

Write-Host "==> Bundling clean relocatable Python 3.12 runtime via uv..."
$Uv = Get-Command uv -ErrorAction SilentlyContinue
if (-not $Uv) {
    irm https://astral.sh/uv/install.ps1 | iex
    $env:PATH = "$HOME\.local\bin;$HOME\.cargo\bin;$env:PATH"
}
# Always use a uv-managed standalone Python 3.12 (never the host system Python,
# which may contain developer editable .pth files or extra site-packages).
uv python install 3.12 --managed-python
if ($LASTEXITCODE -ne 0) { throw "uv python install 3.12 failed ($LASTEXITCODE)" }
$PyExe = (uv python find 3.12 --managed-python)
if ($LASTEXITCODE -ne 0 -or -not $PyExe) { throw "Could not locate uv-managed Python 3.12" }
$PySrcRoot = Split-Path -Parent $PyExe
robocopy $PySrcRoot $RuntimePy /MIR /XD __pycache__ test idlelib tkinter turtledemo ensurepip /XF *.pyc *.pyo | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy Python runtime failed ($LASTEXITCODE)" }

$BundledPy = Join-Path $RuntimePy "python.exe"
uv pip install --break-system-packages --python $BundledPy "pyyaml>=6" "pillow>=10" "requests>=2.28" "chardet>=5" "py7zr>=0.21"
if ($LASTEXITCODE -ne 0) { throw "uv pip install into bundled Python failed ($LASTEXITCODE)" }

Write-Host "==> Bundling Windows mtools..."
if (-not $MtoolsDir) {
    foreach ($cand in @("C:\msys64\ucrt64\bin", "C:\msys64\mingw64\bin", "C:\tools\mtools")) {
        if (Test-Path (Join-Path $cand "mcopy.exe")) {
            $MtoolsDir = $cand
            break
        }
    }
}
if ($MtoolsDir -and (Test-Path $MtoolsDir)) {
    foreach ($tool in @("mtools.exe", "mcopy.exe", "mformat.exe", "mmd.exe", "mattrib.exe", "mdir.exe", "mtype.exe", "mdel.exe", "mdeltree.exe", "mren.exe")) {
        $src = Join-Path $MtoolsDir $tool
        if (Test-Path $src) { Copy-Item $src $RuntimeBin -Force }
    }
    Get-ChildItem $MtoolsDir -Filter "*.dll" -ErrorAction SilentlyContinue | ForEach-Object {
        if ($_.Name -match "^(libgcc|libwinpthread|libiconv|libintl|libstdc|msys-2\.0)") {
            Copy-Item $_.FullName $RuntimeBin -Force
        }
    }
} else {
    Write-Warning "mtools not found automatically — pass -MtoolsDir or install via MSYS2."
}

Write-Host "==> Bundling Windows QEMU (qemu-img + qemu-system-i386 + x86 BIOS ROMs)..."
if (Test-Path $QemuDir) {
    foreach ($f in @("qemu-img.exe", "qemu-system-i386.exe")) {
        $src = Join-Path $QemuDir $f
        if (Test-Path $src) { Copy-Item $src $RuntimeBin -Force }
    }
    Get-ChildItem $QemuDir -Filter "*.dll" | Copy-Item -Destination $RuntimeBin -Force
    $QemuShareDest = Join-Path $RuntimeBin "share"
    New-Item -ItemType Directory -Force -Path $QemuShareDest | Out-Null
    foreach ($pat in @("bios*.bin", "vgabios*.bin", "kvmvapic.bin", "linuxboot*.bin", "multiboot*.bin", "pvh.bin", "pxe-*.rom", "efi-e1000*.rom", "efi-virtio.rom", "sgabios.bin")) {
        foreach ($srcDir in @((Join-Path $QemuDir "share"), $QemuDir)) {
            Get-ChildItem $srcDir -Filter $pat -ErrorAction SilentlyContinue | ForEach-Object {
                Copy-Item $_.FullName -Destination $QemuShareDest -Force
                Copy-Item $_.FullName -Destination $RuntimeBin -Force
            }
        }
    }
} else {
    Write-Warning "QEMU directory '$QemuDir' not found — pass -QemuDir or install QEMU."
}

# Create dosforge.cmd wrapper
@"
@echo off
setlocal
set "HERE=%~dp0"
set "PY=%HERE%..\py\python.exe"
set "SRC=%HERE%..\..\dosforge\src"
set "PYTHONPATH=%SRC%;%PYTHONPATH%"
"%PY%" -m dosforge %*
"@ | Set-Content -Encoding ASCII (Join-Path $RuntimeBin "dosforge.cmd")

# Create Read Me.txt
@"
eXoDOS Toolkit for Windows (x64)
================================

1. Extract this folder anywhere (e.g., C:\Tools\eXoDOS-Toolkit\).
2. Double-click ExoDOSToolkit.exe — Python 3.12, mtools, QEMU, ExoDOSConverter,
   dosforge, MyMenu, and FreeDOS are all bundled (no installer or admin needed).
3. Follow the Setup Wizard to point at your eXoDOS v6 and/or eXoWin3x folder
   and pick your target hardware (MiSTer FPGA AO486 / z486 / eXoWin3x / PCXT
   or Retro PC with PicoGUS / PicoMEM / PicoIDE / ZuluIDE) and DOS base
   (FreeDOS built-in, MS-DOS 7.1, or MS-DOS 6.22).
4. Toggle between eXoDOS and eXoWin3x in the sidebar, pick games, preview
   1990s ANSI art & Box Art, and click Build Pack.
"@ | Set-Content -Encoding UTF8 (Join-Path $StageDir "Read Me.txt")

Write-Host "==> Verifying bundled Python + Converter + dosforge + native tools..."
$W3xScript = Join-Path $ConvDest "scripts\win3x_pack_builder.py"
if (-not (Test-Path $W3xScript)) { throw "Missing bundled eXoWin3x pack builder: $W3xScript" }
$env:PYTHONDONTWRITEBYTECODE = "1"
$env:PYTHONPATH = "$ConvDest;$DosforgeDest"
$savedPath = $env:PATH
$env:PATH = "$RuntimeBin;$RuntimePy;$env:SystemRoot\System32;$env:SystemRoot"
try {
    & $BundledPy -c "import yaml, PIL, requests, chardet, py7zr, packcli.build, packcli.win3x, packcli.direct_zip, dosforge, ansi_studio, mistereadmeans; print('Bundled Windows Python OK')"
    if ($LASTEXITCODE -ne 0) { throw "Bundled Windows Python verification failed ($LASTEXITCODE)" }

    foreach ($reqExe in @("mcopy.exe", "mformat.exe", "mmd.exe", "mdir.exe", "qemu-img.exe", "qemu-system-i386.exe")) {
        $p = Join-Path $RuntimeBin $reqExe
        if (-not (Test-Path $p)) { throw "Required bundled tool missing: $p" }
        $verOut = & $p --version
        if ($LASTEXITCODE -ne 0) { throw "Bundled tool failed to run (missing DLL?): $reqExe ($LASTEXITCODE)" }
        $verOut | Select-Object -First 1
    }

    foreach ($reqRom in @("bios-256k.bin", "vgabios-stdvga.bin")) {
        if (-not (Test-Path (Join-Path $RuntimeBin "share\$reqRom"))) {
            throw "Required QEMU BIOS ROM missing from runtime\bin\share\: $reqRom"
        }
    }

    & (Join-Path $RuntimeBin "dosforge.cmd") --version
    if ($LASTEXITCODE -ne 0) { throw "Bundled dosforge.cmd failed ($LASTEXITCODE)" }
} finally {
    $env:PATH = $savedPath
}

Write-Host "==> Creating portable ZIP: $ZipPath"
if (Test-Path $ZipPath) { Remove-Item -Force $ZipPath }
Compress-Archive -Path "$StageDir\*" -DestinationPath $ZipPath -CompressionLevel Optimal

Write-Host ""
Write-Host "=== Windows Release Ready ==="
Get-Item $ZipPath | Select-Object Name, @{N='SizeMB';E={[math]::Round($_.Length/1MB, 1)}}
