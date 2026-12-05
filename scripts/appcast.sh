#!/usr/bin/env bash
# Sign a release zip into dist/updates and refresh dist/appcast.xml.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=sparkle-lib.sh
source "$SCRIPT_DIR/sparkle-lib.sh"

DIST_DIR="$ROOT/dist"
UPDATES_DIR="$DIST_DIR/updates"

[[ $# -eq 1 ]] || { echo "usage: $0 dist/CleanSlate-<version>.zip" >&2; exit 2; }
zip_path="$1"
[[ "$zip_path" = /* ]] || zip_path="$ROOT/$zip_path"
[[ -f "$zip_path" ]] || { echo "zip file not found: $zip_path" >&2; exit 1; }

mkdir -p "$UPDATES_DIR"
cp "$zip_path" "$UPDATES_DIR/"
notes_path="${zip_path%.zip}.md"
[[ -f "$notes_path" ]] && cp "$notes_path" "$UPDATES_DIR/"

sparkle_bin="$("$ROOT/scripts/sparkle-tools.sh")"
if [[ -n "${SPARKLE_KEY_FILE:-}" ]]; then
  # Private key exported with `generate_keys --account <account> -x <file>`; avoids a Keychain prompt.
  "$sparkle_bin/generate_appcast" --ed-key-file "$SPARKLE_KEY_FILE" "$UPDATES_DIR"
else
  "$sparkle_bin/generate_appcast" --account "$SPARKLE_ACCOUNT" "$UPDATES_DIR"
fi

updates_appcast="$UPDATES_DIR/appcast.xml"
[[ -f "$updates_appcast" ]] || { echo "generate_appcast did not create $updates_appcast" >&2; exit 1; }

"$ROOT/scripts/rewrite-appcast-urls.py" "$updates_appcast"
cp "$updates_appcast" "$DIST_DIR/appcast.xml"
echo "$DIST_DIR/appcast.xml"
