#!/usr/bin/env bash
# Build, (notarize when possible), zip, sign the Sparkle update and publish a GitHub release.
#
#   ./scripts/release.sh --preflight   check prerequisites only
#   ./scripts/release.sh --prepare     build + zip + appcast into dist/, no upload
#   ./scripts/release.sh               everything, including the GitHub release
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT"
# shellcheck source=sparkle-lib.sh
source "$SCRIPT_DIR/sparkle-lib.sh"
parse_versions

MODE="${1:-publish}"

preflight() {
  local ok=0
  echo "Clean Slate $MARKETING ($BUILD) → $GH_REPO $TAG"
  command -v gh >/dev/null && echo "  gh: ok" || { echo "  gh: missing"; ok=1; }
  gh auth status >/dev/null 2>&1 && echo "  gh auth: ok" || { echo "  gh auth: missing"; ok=1; }
  local bin; bin="$("$SCRIPT_DIR/sparkle-tools.sh")"
  if [[ -n "${SPARKLE_KEY_FILE:-}" && -f "$SPARKLE_KEY_FILE" ]]; then
    echo "  Sparkle key file: ok"
  elif "$bin/generate_keys" --account "$SPARKLE_ACCOUNT" -p >/dev/null 2>&1; then
    echo "  Sparkle key '$SPARKLE_ACCOUNT': ok"
  else
    echo "  Sparkle key '$SPARKLE_ACCOUNT': missing (generate_keys --account $SPARKLE_ACCOUNT)"; ok=1
  fi
  [[ -f "$NOTES" ]] && echo "  notes: $NOTES" || { echo "  notes: missing $NOTES"; ok=1; }
  if security find-identity -v -p codesigning 2>/dev/null | grep -q "Developer ID Application"; then
    echo "  Developer ID: present (will sign with hardened runtime)"
    xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >/dev/null 2>&1 \
      && echo "  notary profile '$NOTARY_PROFILE': ok" \
      || echo "  notary profile '$NOTARY_PROFILE': missing (zip will not be notarized)"
  else
    echo "  Developer ID: missing (ad-hoc signed, not notarized)"
  fi
  if [[ "$MODE" == "publish" ]]; then
    [[ -z "$(git status --porcelain)" ]] && echo "  git: clean" || { echo "  git: uncommitted changes"; ok=1; }
    if gh release view "$TAG" -R "$GH_REPO" >/dev/null 2>&1; then echo "  release $TAG: already exists"; ok=1; fi
  fi
  return $ok
}

if [[ "$MODE" == "--preflight" ]]; then MODE=publish; preflight; exit $?; fi
preflight

"$SCRIPT_DIR/build.sh"

if security find-identity -v -p codesigning 2>/dev/null | grep -q "Developer ID Application" \
   && xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >/dev/null 2>&1; then
  ditto -c -k --keepParent "build/Clean Slate.app" build/CleanSlate-notarize.zip
  xcrun notarytool submit build/CleanSlate-notarize.zip --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "build/Clean Slate.app"
fi

mkdir -p dist
rm -f "$ZIP" "$STABLE_ZIP"
ditto -c -k --sequesterRsrc --keepParent "build/Clean Slate.app" "$ZIP"
cp "$ZIP" "$STABLE_ZIP"
"$SCRIPT_DIR/appcast.sh" "$ZIP"
( cd dist && shasum -a 256 "$(basename "$ZIP")" CleanSlate.zip > SHA256SUMS.txt )
cat dist/SHA256SUMS.txt

if [[ "$MODE" == "--prepare" ]]; then
  echo "prepared in dist/ (not published)"; exit 0
fi

git push origin HEAD
gh release create "$TAG" -R "$GH_REPO" --title "Clean Slate $MARKETING" --notes-file "$NOTES" \
  "$ZIP" "$STABLE_ZIP" dist/appcast.xml "$NOTES" dist/SHA256SUMS.txt
echo "published: https://github.com/$GH_REPO/releases/tag/$TAG"
