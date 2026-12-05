# Shared constants and helpers for build/appcast/release scripts.
# Source only; do not execute.

GH_REPO="${GH_REPO:-Hemmingsson/macos-clean-slate}"
FEED_URL="https://github.com/${GH_REPO}/releases/latest/download/appcast.xml"
SPARKLE_ACCOUNT="${SPARKLE_ACCOUNT:-macos-clean-slate}"   # Keychain account of the EdDSA key
NOTARY_PROFILE="${NOTARY_PROFILE:-clean-slate-notary}"
export GH_REPO FEED_URL

sparkle_root() {
  cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd
}

# Sets MARKETING, BUILD, TAG, ZIP, STABLE_ZIP, NOTES from Resources/Info.plist.
parse_versions() {
  local root plist
  root="$(sparkle_root)"
  plist="$root/Resources/Info.plist"
  MARKETING="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist")"
  BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$plist")"
  TAG="v${MARKETING}"
  ZIP="$root/dist/CleanSlate-${MARKETING}.zip"
  STABLE_ZIP="$root/dist/CleanSlate.zip"
  NOTES="$root/dist/CleanSlate-${MARKETING}.md"
}
