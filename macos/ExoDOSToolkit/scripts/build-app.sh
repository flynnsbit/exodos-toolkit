#!/bin/bash
# Build a double-clickable eXoDOS Toolkit.app and copy it to ~/Applications.
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
APP="eXoDOS Toolkit.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp ".build/release/ExoDOSToolkit" "$APP/Contents/MacOS/ExoDOSToolkit"
cp "scripts/Info.plist" "$APP/Contents/Info.plist"
cp "scripts/install-runtime.sh" "$APP/Contents/Resources/install-runtime.sh"
chmod +x "$APP/Contents/Resources/install-runtime.sh"
# The engine ships inside the app so a double-click does not need a git checkout.
rsync -a --delete \
  --exclude '.git' --exclude '.venv' --exclude '__pycache__' --exclude '*.pyc' \
  --exclude '.grok' --exclude 'out' \
  "$HOME/Projects/ExoDOSConverter/" "$APP/Contents/Resources/ExoDOSConverter/"
mkdir -p "$APP/Contents/Resources/dosforge"
rsync -a --delete \
  --exclude '__pycache__' --exclude '*.pyc' \
  "$HOME/Projects/dosforge/src/" "$APP/Contents/Resources/dosforge/src/"
# Bundle GPL/BSD FreeDOS slim assets so testing works with zero floppies.
if [[ -d "$HOME/Projects/dosforge/dosassets/freedos" ]]; then
  mkdir -p "$APP/Contents/Resources/dosassets"
  rsync -a --delete \
    "$HOME/Projects/dosforge/dosassets/freedos/" "$APP/Contents/Resources/dosassets/freedos/"
fi
codesign --force --sign - "$APP"
mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/eXoDOS Toolkit.app"
cp -R "$APP" "$HOME/Applications/eXoDOS Toolkit.app"
echo "Built $HOME/Applications/eXoDOS Toolkit.app"
