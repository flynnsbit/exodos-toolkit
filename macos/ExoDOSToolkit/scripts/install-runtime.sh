#!/bin/bash
# Install qemu, mtools, cabextract, and Python for eXoDOS Toolkit.
# Python lands in ~/.exodos-toolkit (or reuses ~/.mister-dos-pack if present).
# Disk tools come from Homebrew.
# Creating /opt/homebrew asks for an administrator password once.
# Safe to run again.
set -euo pipefail

DEFAULT_ROOT="$HOME/.exodos-toolkit"
if [[ ! -d "$DEFAULT_ROOT" && -d "$HOME/.mister-dos-pack" ]]; then
  DEFAULT_ROOT="$HOME/.mister-dos-pack"
fi
ROOT="${EXODOS_TOOLKIT_RUNTIME:-${MISTER_PACK_RUNTIME:-$DEFAULT_ROOT}}"
PY="$ROOT/py"
BIN="$ROOT/bin"
UV="$ROOT/bin/uv"
if [[ ! -x "$UV" && -x "$HOME/.local/bin/uv" ]]; then
  UV="$HOME/.local/bin/uv"
fi

mkdir -p "$BIN"
echo "Runtime directory: $ROOT"

if [[ ! -x "$UV" ]]; then
  echo "Downloading uv…"
  curl -LsSf https://astral.sh/uv/install.sh | env UV_INSTALL_DIR="$BIN" UV_UNMANAGED_INSTALL="$BIN" UV_NO_MODIFY_PATH=1 sh
  UV="$BIN/uv"
fi

if [[ ! -x "$PY/bin/python3" ]]; then
  echo "Installing Python 3.12…"
  "$UV" python install 3.12
  "$UV" venv --python 3.12 "$PY"
fi

echo "Installing Python packages…"
"$UV" pip install --python "$PY/bin/python3" \
  "pyyaml>=6" "pillow>=10" "requests>=2.28" "chardet>=5" "textual>=0.65" "py7zr>=0.21" "sv-ttk>=2.6"

cat > "$BIN/dosforge" << 'EOF'
#!/bin/bash
HERE="$(cd "$(dirname "$0")" && pwd)"
PY="$HERE/../py/bin/python3"
SRC="${MISTER_DOSFORGE_SRC:-$HERE/../dosforge-src}"
if [[ ! -d "$SRC/dosforge" ]]; then
  echo "dosforge source not found at $SRC" >&2
  exit 1
fi
export PYTHONPATH="$SRC${PYTHONPATH:+:$PYTHONPATH}"
exec "$PY" -m dosforge "$@"
EOF
chmod +x "$BIN/dosforge"

if [[ ! -e "$ROOT/dosforge-src" && -d "$HOME/Projects/dosforge/src/dosforge" ]]; then
  ln -sfn "$HOME/Projects/dosforge/src" "$ROOT/dosforge-src"
fi

tool_bin() {
  local dir="$1"
  [[ -x "$dir/qemu-system-i386" && -x "$dir/qemu-img" && -x "$dir/mformat" && -x "$dir/mcopy" && -x "$dir/cabextract" ]]
}

TOOLBIN=""
for dir in /opt/homebrew/bin /usr/local/bin "$ROOT/prefix/bin"; do
  if tool_bin "$dir"; then
    TOOLBIN="$dir"
    break
  fi
done

if [[ -z "$TOOLBIN" ]]; then
  echo "macOS will ask for your password once, to create /opt/homebrew."
  owner="$(id -un)"
  /usr/bin/osascript -e "do shell script \"mkdir -p /opt/homebrew && chown ${owner}:staff /opt/homebrew && chmod 755 /opt/homebrew\" with administrator privileges"
  if [[ ! -x /opt/homebrew/bin/brew ]] || [[ ! -d /opt/homebrew/.git ]]; then
    echo "Installing Homebrew…"
    # /opt is owned by root, so keep the directory and replace what is inside it.
    find /opt/homebrew -mindepth 1 -maxdepth 1 -exec rm -rf {} +
    git clone --depth 1 --branch main https://github.com/Homebrew/brew /opt/homebrew
  fi
  echo "Installing qemu, mtools, and cabextract…"
  export NONINTERACTIVE=1
  export HOMEBREW_NO_ANALYTICS=1
  export HOMEBREW_NO_ENV_HINTS=1
  /opt/homebrew/bin/brew install qemu mtools cabextract
  TOOLBIN="/opt/homebrew/bin"
fi

echo "Checking tools…"
"$TOOLBIN/qemu-img" --version | head -1
"$TOOLBIN/qemu-system-i386" --version | head -1
test -x "$TOOLBIN/mformat"
test -x "$TOOLBIN/mcopy"
"$TOOLBIN/cabextract" --version | head -1
"$PY/bin/python3" -c 'import sys, yaml, PIL, requests, textual; print("python", sys.version.split()[0])'
echo "Runtime ready."
