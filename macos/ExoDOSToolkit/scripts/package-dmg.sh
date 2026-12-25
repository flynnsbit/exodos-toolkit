#!/bin/bash
# Build a self-contained eXoDOS Toolkit.app (zero Homebrew, zero admin password)
# and package it into a drag-to-Applications macOS .dmg under dist/.
#
# Optional environment variables:
#   SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)"
#   NOTARY_PROFILE="your-notarytool-keychain-profile"
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

ARCH="$(uname -m)"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' scripts/Info.plist)"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"

APP_NAME="eXoDOS Toolkit.app"
DIST_DIR="$ROOT/dist"
STAGING_DIR="$DIST_DIR/dmg-staging"
APP="$STAGING_DIR/$APP_NAME"
DMG_PATH="$DIST_DIR/eXoDOS-Toolkit-${VERSION}-${ARCH}.dmg"

echo "==> Building Swift release binary (${ARCH})..."
swift build -c release

rm -rf "$STAGING_DIR"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/runtime/bin" "$APP/Contents/Resources/runtime/lib" "$APP/Contents/Resources/runtime/share/qemu"

cp ".build/release/ExoDOSToolkit" "$APP/Contents/MacOS/ExoDOSToolkit"
cp "scripts/Info.plist" "$APP/Contents/Info.plist"
cp "scripts/install-runtime.sh" "$APP/Contents/Resources/install-runtime.sh"
chmod +x "$APP/Contents/Resources/install-runtime.sh"

echo "==> Bundling ExoDOSConverter, dosforge, and FreeDOS..."
rsync -a --delete \
  --exclude '.git' --exclude '.venv' --exclude '__pycache__' --exclude '*.pyc' \
  --exclude '.grok' --exclude 'out' --exclude '.pytest_cache' \
  "$HOME/Projects/ExoDOSConverter/" "$APP/Contents/Resources/ExoDOSConverter/"

mkdir -p "$APP/Contents/Resources/dosforge"
rsync -a --delete \
  --exclude '__pycache__' --exclude '*.pyc' \
  "$HOME/Projects/dosforge/src/" "$APP/Contents/Resources/dosforge/src/"

if [[ -d "$HOME/Projects/dosforge/dosassets/freedos" ]]; then
  mkdir -p "$APP/Contents/Resources/dosassets"
  rsync -a --delete \
    "$HOME/Projects/dosforge/dosassets/freedos/" "$APP/Contents/Resources/dosassets/freedos/"
fi

echo "==> Bundling native disk tools (mtools, cabextract, qemu-img, qemu-system-i386)..."
BREW_PREFIX="${BREW_PREFIX:-$(/opt/homebrew/bin/brew --prefix 2>/dev/null || echo /opt/homebrew)}"
RUNTIME_BIN="$APP/Contents/Resources/runtime/bin"
RUNTIME_LIB="$APP/Contents/Resources/runtime/lib"
RUNTIME_QEMU_SHARE="$APP/Contents/Resources/runtime/share/qemu"

MTOOLS_ORIG="$(readlink -f "$BREW_PREFIX/bin/mtools")"
CABEXTRACT_ORIG="$(readlink -f "$BREW_PREFIX/bin/cabextract")"
QEMU_IMG_ORIG="$(readlink -f "$BREW_PREFIX/bin/qemu-img")"
QEMU_I386_ORIG="$(readlink -f "$BREW_PREFIX/bin/qemu-system-i386")"

cp "$MTOOLS_ORIG" "$RUNTIME_BIN/mtools"
chmod +x "$RUNTIME_BIN/mtools"
for alias in mformat mcopy mmd mattrib mdir mtype mdel mdeltree mren; do
  ln -sf mtools "$RUNTIME_BIN/$alias"
done

cp "$CABEXTRACT_ORIG" "$RUNTIME_BIN/cabextract"
cp "$QEMU_IMG_ORIG" "$RUNTIME_BIN/qemu-img"
cp "$QEMU_I386_ORIG" "$RUNTIME_BIN/qemu-system-i386"
chmod +x "$RUNTIME_BIN/cabextract" "$RUNTIME_BIN/qemu-img" "$RUNTIME_BIN/qemu-system-i386"

# Copy only PC/x86 firmware ROMs needed by qemu-system-i386 (skip huge multi-arch ROMs).
QEMU_SHARE_SRC="$BREW_PREFIX/share/qemu"
for pattern in 'bios*.bin' 'vgabios*.bin' 'kvmvapic.bin' 'linuxboot*.bin' 'multiboot*.bin' 'pvh.bin' 'pxe-*.rom' 'efi-e1000*.rom' 'efi-virtio.rom' 'sgabios.bin'; do
  for f in "$QEMU_SHARE_SRC"/$pattern; do
    [[ -f "$f" ]] && cp "$f" "$RUNTIME_QEMU_SHARE/"
  done
done
if [[ -d "$QEMU_SHARE_SRC/keymaps" ]]; then
  mkdir -p "$RUNTIME_QEMU_SHARE/keymaps"
  cp "$QEMU_SHARE_SRC/keymaps/common" "$QEMU_SHARE_SRC/keymaps/modifiers" "$QEMU_SHARE_SRC/keymaps/en-us" "$RUNTIME_QEMU_SHARE/keymaps/" 2>/dev/null || true
fi

echo "==> Relocating Mach-O dylibs into bundle..."
python3 "$ROOT/scripts/relocate_dylibs.py" \
  "$RUNTIME_BIN" \
  "$RUNTIME_LIB" \
  "mtools=$MTOOLS_ORIG" \
  "cabextract=$CABEXTRACT_ORIG" \
  "qemu-img=$QEMU_IMG_ORIG" \
  "qemu-system-i386=$QEMU_I386_ORIG"

echo "==> Bundling relocatable Python 3.12 runtime..."
UV_BIN=""
for cand in "$HOME/.exodos-toolkit/bin/uv" "$HOME/.mister-dos-pack/bin/uv" "$HOME/.local/bin/uv" "$BREW_PREFIX/bin/uv"; do
  if [[ -x "$cand" ]]; then
    UV_BIN="$cand"
    break
  fi
done
if [[ -z "$UV_BIN" ]]; then
  echo "ERROR: uv not found (needed to locate standalone Python 3.12)" >&2
  exit 1
fi

PY_SRC_BIN="$("$UV_BIN" python find 3.12)"
PY_SRC_ROOT="$(cd "$(dirname "$PY_SRC_BIN")/.." && pwd)"
RUNTIME_PY="$APP/Contents/Resources/runtime/py"

rsync -a \
  --exclude '__pycache__' --exclude '*.pyc' --exclude '*.pyo' \
  --exclude 'lib/python3.12/test' \
  --exclude 'lib/python3.12/idlelib' \
  --exclude 'lib/python3.12/tkinter' \
  --exclude 'lib/python3.12/turtledemo' \
  --exclude 'lib/python3.12/ensurepip' \
  --exclude 'share' \
  "$PY_SRC_ROOT/" "$RUNTIME_PY/"

rm -f "$RUNTIME_PY/lib/python3.12/EXTERNALLY-MANAGED"
"$UV_BIN" pip install --python "$RUNTIME_PY/bin/python3" --break-system-packages \
  "pyyaml>=6" "pillow>=10" "requests>=2.28" "chardet>=5" "py7zr>=0.20"

find "$RUNTIME_PY" -name '__pycache__' -type d -exec rm -rf {} + 2>/dev/null || true

# Create relocatable dosforge CLI wrapper inside bundled runtime/bin
cat > "$RUNTIME_BIN/dosforge" << 'EOF'
#!/bin/bash
HERE="$(cd "$(dirname "$0")" && pwd)"
PY="$HERE/../py/bin/python3"
SRC="${MISTER_DOSFORGE_SRC:-$HERE/../../dosforge/src}"
export PYTHONPATH="$SRC${PYTHONPATH:+:$PYTHONPATH}"
exec "$PY" -m dosforge "$@"
EOF
chmod +x "$RUNTIME_BIN/dosforge"

echo "==> Signing bundled Mach-O binaries..."
SIGN_ARGS=(--force --sign "$SIGN_IDENTITY")
if [[ "$SIGN_IDENTITY" != "-" ]]; then
  SIGN_ARGS+=(--options runtime --timestamp)
fi

while IFS= read -r -d '' macho; do
  if file "$macho" | grep -q "Mach-O"; then
    codesign "${SIGN_ARGS[@]}" "$macho"
  fi
done < <(find "$APP/Contents/Resources/runtime" -type f \( -name '*.dylib' -o -name '*.so' -o -perm -111 \) -print0)

echo "==> Verifying bundled tools run self-contained..."
"$RUNTIME_BIN/mcopy" --version | head -1
"$RUNTIME_BIN/cabextract" --version | head -1
"$RUNTIME_BIN/qemu-img" --version | head -1
"$RUNTIME_BIN/qemu-system-i386" --version | head -1
PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$APP/Contents/Resources/ExoDOSConverter:$APP/Contents/Resources/dosforge/src" \
  "$RUNTIME_PY/bin/python3" -c "import yaml, PIL, requests, chardet, py7zr, packcli.build, packcli.win3x, packcli.direct_zip, dosforge; print('Bundled Python OK')"
find "$APP/Contents/Resources" -name '__pycache__' -type d -exec rm -rf {} + 2>/dev/null || true

echo "==> Signing app bundle..."
codesign "${SIGN_ARGS[@]}" "$APP"
codesign --verify --deep --strict "$APP"

echo "==> Installing self-contained app to ~/Applications/eXoDOS Toolkit.app..."
mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/eXoDOS Toolkit.app"
cp -R "$APP" "$HOME/Applications/eXoDOS Toolkit.app"

echo "==> Creating drag-to-Applications DMG..."
ln -s /Applications "$STAGING_DIR/Applications"
cat > "$STAGING_DIR/Read Me.txt" << 'EOF'
eXoDOS Toolkit for macOS
========================

1. Drag "eXoDOS Toolkit.app" onto the "Applications" folder.
2. Open eXoDOS Toolkit from Applications.
   (If macOS says the app cannot be verified on an unsigned build,
    Right-Click the app and choose Open, or run in Terminal:
    xattr -cr "/Applications/eXoDOS Toolkit.app")
3. Choose your eXoDOS and/or eXoWin3x folder (toggle between eXoDOS and
   eXoWin3x right at the top of the sidebar).
4. Pick your target hardware (MiSTer AO486 / z486 / eXoWin3x / PCXT, or
   Retro PC with PicoGUS, PicoMEM, PicoIDE, or ZuluIDE) and DOS base:
   - MS-DOS 7.1 (Win95 OSR2, FAT32): Choose your Windows 95 OSR2 Boot.img
     file (not bundled). Best compatibility, no 2 GB disk limit, and
     automatically W3XSTART-patched for eXoWin3x Windows 3.1 packs.
   - FreeDOS (Built-in, FAT32): Ready immediately for eXoDOS with no floppy.
   - MS-DOS 6.22 (FAT16): Choose your MS-DOS 6.22 Disk1-Disk3 .img files
     (limited to ~1.9 GB max VHD size).
5. Pick one or more games and click Build Pack.
6. Copy the finished .vhd and cd/ (or floppy/) folders to your MiSTer SD card
   (/media/fat/games/AO486/ for DOS or /media/fat/games/Z486/ for eXoWin3x)
   or your retro PC storage (PicoMEM / PicoGUS / PicoIDE / ZuluIDE).
EOF

rm -f "$DMG_PATH"
hdiutil create \
  -volname "eXoDOS Toolkit" \
  -srcfolder "$STAGING_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

if [[ "$SIGN_IDENTITY" != "-" && -n "${NOTARY_PROFILE:-}" ]]; then
  echo "==> Submitting DMG for Apple notarization..."
  xcrun notarytool submit "$DMG_PATH" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$DMG_PATH"
fi

echo ""
echo "=== Release ready ==="
ls -lh "$DMG_PATH"
du -sh "$APP"
