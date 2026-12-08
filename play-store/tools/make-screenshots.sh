#!/usr/bin/env bash
# Renders the Play Store phone screenshots (1080x1920) from the app's own
# widgets, in a scratch copy that behaves like an Android phone.
#
#   play-store/tools/make-screenshots.sh [output dir]
#
# Needs Flutter (the version in .github/workflows/release.yml) on PATH.
# Roboto and the Material icons come from the Flutter SDK; the monospace
# address uses DejaVu Sans Mono when it is installed.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
out="${1:-$repo/play-store/screenshots/phone}"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$out" "$work/packages"

copy() { # copy <from> <to> <excluded names...>
  local from="$1" to="$2" args=() x; shift 2
  for x in "$@"; do args+=(--exclude="./$x"); done
  mkdir -p "$to"
  (cd "$from" && tar cf - "${args[@]}" .) | (cd "$to" && tar xf -)
}
copy "$repo/app" "$work/app" build .dart_tool android ios macos windows linux test
copy "$repo/packages/transfer_server" "$work/packages/transfer_server" .dart_tool
python3 -I "$here/patch_for_android.py" "$work/app"
mkdir -p "$work/app/test"
cp "$here/store_screenshots_test.dart" "$work/app/test/"

cd "$work/app"
flutter pub get >/dev/null
# One run per scene: see the note at the top of the test file.
scenes=(01-home 02-choose-files 03-scan-code 04-sending 05-receive-approval
        06-files-received 07-hotspot 08-privacy-settings)
if [ -n "${GT_SCENES:-}" ]; then read -ra scenes <<< "$GT_SCENES"; fi
for scene in "${scenes[@]}"; do
  GT_SHOTS_OUT="$out" flutter test test/store_screenshots_test.dart \
    --reporter expanded --plain-name "$scene"
done
ls -1 "$out"
