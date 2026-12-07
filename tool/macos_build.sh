#!/usr/bin/env bash
# Builds the macOS app and opens the folder that contains it.
#
# A quick build for development: the app is signed for this Mac only (not
# notarized). On another Mac, Gatekeeper blocks it the first time. The disk
# image that gets published is built, signed and notarized by
# tool/macos_release.sh (docs/MACOS-SIGNING.md).
set -euo pipefail
cd "$(dirname "$0")/../app"

flutter build macos --release
app="build/macos/Build/Products/Release/GeniusTransfer.app"
echo "Built app/$app"
open -R "$app"
