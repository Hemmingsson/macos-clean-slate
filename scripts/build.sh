#!/usr/bin/env bash
# Build Clean Slate as a universal (Apple Silicon + Intel) app bundle: "build/Clean Slate.app".
#
# Usage:
#   ./scripts/build.sh            build "build/Clean Slate.app"
#   ./scripts/build.sh --install  also replace "~/Applications/Clean Slate.app" with it
#
# Signs with a Developer ID Application identity when one is installed
# (hardened runtime + timestamp), otherwise ad-hoc.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

INSTALL=0
for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=1 ;;
    -h|--help) echo "usage: $0 [--install]"; exit 0 ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done

APP="build/Clean Slate.app"
ICNS="build/AppIcon.icns"
ARCHS=(--arch arm64 --arch x86_64)

swift build -c release "${ARCHS[@]}"
BIN_DIR="$(swift build -c release "${ARCHS[@]}" --show-bin-path)"
[[ -x "$BIN_DIR/CleanSlate" ]] || { echo "error: executable not found in $BIN_DIR" >&2; exit 1; }
[[ -d "$BIN_DIR/Sparkle.framework" ]] || { echo "error: Sparkle.framework not found in $BIN_DIR" >&2; exit 1; }

# The icon is generated once and cached (delete build/AppIcon.icns to regenerate).
mkdir -p build
[[ -f "$ICNS" ]] || swift tools/make_icon.swift build

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Frameworks"
cp "$BIN_DIR/CleanSlate" "$APP/Contents/MacOS/CleanSlate"
ditto "$BIN_DIR/Sparkle.framework" "$APP/Contents/Frameworks/Sparkle.framework"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp "$ICNS" "$APP/Contents/Resources/AppIcon.icns"
cp -R Resources/ThirdPartyLicenses "$APP/Contents/Resources/ThirdPartyLicenses"
plutil -lint "$APP/Contents/Info.plist" >/dev/null

IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | grep -o '"Developer ID Application[^"]*"' | head -n1 | tr -d '"' || true)"
if [[ -n "$IDENTITY" ]]; then
  SIGN=(--force --options runtime --timestamp -s "$IDENTITY")
  echo "signing with: $IDENTITY"
else
  SIGN=(--force -s -)
  echo "signing: ad-hoc (no Developer ID Application identity installed)"
fi

# Sign inside-out: Sparkle helpers, the framework, then the app.
SPK="$APP/Contents/Frameworks/Sparkle.framework/Versions/B"
for item in "$SPK/XPCServices/Installer.xpc" "$SPK/XPCServices/Downloader.xpc" "$SPK/Autoupdate" "$SPK/Updater.app"; do
  [[ -e "$item" ]] && codesign "${SIGN[@]}" "$item"
done
codesign "${SIGN[@]}" "$APP/Contents/Frameworks/Sparkle.framework"
codesign "${SIGN[@]}" "$APP"
codesign --verify --deep --strict "$APP"

echo "built: $ROOT/$APP"

if [[ "$INSTALL" -eq 1 ]]; then
  DEST="$HOME/Applications/Clean Slate.app"
  mkdir -p "$HOME/Applications"
  rm -rf "$DEST"
  ditto "$APP" "$DEST"
  echo "installed: $DEST"
fi
