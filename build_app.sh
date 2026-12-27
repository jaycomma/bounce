#!/bin/bash
# Builds the app. SNAP=-DSNAP adds bounce://shot-<screen>, which saves pictures of the screens (test builds only).
set -eo pipefail
. "$(dirname "$0")/env.sh"
"$P/ios14-clang" -fobjc-arc $SNAP -Os -Wall -Wno-deprecated-declarations -Wno-unused-variable -framework UIKit -framework Foundation -framework QuartzCore \
  -framework CoreGraphics -framework UniformTypeIdentifiers -framework UserNotifications -o "$P/bin/Bounce" "$D"/src/app/*.m "$D"/src/app/*.c
echo APP_OK
