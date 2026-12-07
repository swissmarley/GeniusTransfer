#!/usr/bin/env bash
# Builds GeniusTransfer for macOS and packages it as a signed, notarized disk image.
#
#   tool/macos_release.sh [--output-dir <folder>] [--ad-hoc]
#
# The result is <folder>/GeniusTransfer-<version>-macos-universal.dmg (default folder: build/macos-release).
#
# Release build (default). Everything runs with the Developer ID Application identity:
#   1. flutter build macos --release (the maintainer's Xcode signing team is removed for the build only)
#   2. scripts/macos/sign-app.sh: inside-out Developer ID signature, secure timestamp, hardened runtime and the
#      sandbox entitlements of app/macos/Runner/Release.entitlements
#   3. scripts/macos/notarize.sh: the app is notarized by Apple and the ticket is stapled to it
#   4. the disk image is created from the stapled app, then signed, notarized and stapled
#      (scripts/macos/finalize-dmg.sh)
#   5. scripts/macos/verify.sh checks the image like Gatekeeper does on a visitor's Mac
# No provisioning profile is needed: the entitlements are plain App Sandbox ones. A failure stops the script and
# nothing is left in the output folder that was not verified.
#
# Where the identity and the notarization credentials come from (docs/MACOS-SIGNING.md):
#   CI     .github/workflows/release.yml imports them from the repository secrets (scripts/macos/ci-keychain.sh).
#   local  the "Developer ID Application" certificate in your login keychain, and NOTARY_PROFILE (a profile made
#          with `xcrun notarytool store-credentials`) or APPLE_API_KEY/APPLE_API_KEY_ID/APPLE_API_ISSUER or
#          APPLE_ID/APPLE_APP_SPECIFIC_PASSWORD/APPLE_TEAM_ID.
#
# --ad-hoc skips the identity and Apple: the app is only signed for this Mac, like before notarization was set up,
# and the image is NOT accepted by other Macs. It exists for try-runs without a certificate; never publish it.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
kit="$root/scripts/macos"
# shellcheck source=../scripts/macos/lib.sh
. "$kit/lib.sh"

output_dir="$root/build/macos-release"
ad_hoc=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --output-dir) output_dir="${2:?--output-dir needs a folder}"; shift 2 ;;
    --ad-hoc) ad_hoc=1; shift ;;
    *) die "Unknown option $1. Usage: tool/macos_release.sh [--output-dir <folder>] [--ad-hoc]" ;;
  esac
done

require_macos
need flutter
need hdiutil
need ditto

version="${TAG:-}"
if [[ -z "$version" ]]; then
  version="$(sed -n 's/^version: \([^+]*\).*/\1/p' "$root/app/pubspec.yaml")"
fi
[[ -n "$version" ]] || die "Cannot read the version from app/pubspec.yaml."

if [[ "$ad_hoc" -eq 0 ]]; then
  # Fail before the long build when the identity or the credentials are missing.
  resolve_identity
  has_notary_credentials || die "No notarization credentials. Run: xcrun notarytool store-credentials swissmarley-notary (then export NOTARY_PROFILE=swissmarley-notary), or set APPLE_API_KEY/APPLE_API_KEY_ID/APPLE_API_ISSUER, or APPLE_ID/APPLE_APP_SPECIFIC_PASSWORD/APPLE_TEAM_ID. Use --ad-hoc for a try-run."
fi

work="$(mktemp -d)"
pbx="$root/app/macos/Runner.xcodeproj/project.pbxproj"
cp "$pbx" "$work/project.pbxproj.orig"
cleanup() {
  # Put the project file back so a local build leaves the working tree as it was.
  cat "$work/project.pbxproj.orig" > "$pbx"
  rm -rf "$work"
}
trap cleanup EXIT

# The project is set up for the maintainer's Xcode team (automatic signing). Xcode must not try to sign: the app is
# signed by sign-app.sh below, with the Developer ID identity and the hardened runtime.
info "Building the macOS app"
sed -e '/DEVELOPMENT_TEAM = /d' \
  -e 's/CODE_SIGN_STYLE = Automatic;/CODE_SIGN_STYLE = Manual;/' \
  -e 's/CODE_SIGN_IDENTITY = "[^"]*";/CODE_SIGN_IDENTITY = "-";/' \
  "$work/project.pbxproj.orig" > "$work/project.pbxproj.build"
cat "$work/project.pbxproj.build" > "$pbx"
(cd "$root/app" && flutter build macos --release)

built="$root/app/build/macos/Build/Products/Release/GeniusTransfer.app"
[[ -d "$built" ]] || die "The build did not produce $built."

# Work on a copy: the Flutter build folder is not changed by signing and stapling.
app="$work/GeniusTransfer.app"
ditto "$built" "$app"

if [[ "$ad_hoc" -eq 1 ]]; then
  warn "Ad-hoc build: not signed with a Developer ID and not notarized. Other Macs will block it."
  codesign --force --deep --sign - "$app"
else
  "$kit/sign-app.sh" --entitlements "$root/app/macos/Runner/Release.entitlements" "$app"
  "$kit/notarize.sh" "$app"
fi

# The image is built from the stapled app (ditto keeps the ticket, the symlinks inside frameworks and the extended
# attributes that cp -R can lose).
stage="$work/image"
mkdir -p "$stage"
ditto "$app" "$stage/GeniusTransfer.app"
ln -s /Applications "$stage/Applications"
dmg_name="GeniusTransfer-${version}-macos-universal.dmg"
hdiutil create -volname GeniusTransfer -srcfolder "$stage" -ov -format UDZO "$work/$dmg_name"

if [[ "$ad_hoc" -eq 0 ]]; then
  "$kit/finalize-dmg.sh" "$work/$dmg_name"
  "$kit/verify.sh" "$work/$dmg_name"
fi

mkdir -p "$output_dir"
# Stapling changed the file, so this is the copy that gets published and checksummed.
cp "$work/$dmg_name" "$output_dir/$dmg_name"
info "Done: $output_dir/$dmg_name"
