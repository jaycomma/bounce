#!/bin/bash
# Makes release/: the .deb, the matching source archive and their checksums.
set -eo pipefail
. "$(dirname "$0")/env.sh"; unset SNAP
V=$(sed -n 's/^Version: //p' "$D/src/pkg/DEBIAN/control"); R="$D/release"
bash "$D/build_core.sh" && bash "$D/package.sh"
mkdir -p "$R"; rm -f "$R"/Bounce_*.deb "$R"/bounce-*-source.tar.gz; cp "$P/Bounce_${V}_iphoneos-arm.deb" "$R/"
tar -C "$D" --exclude=./release --exclude=./old --exclude=./.git --exclude=./preview.png --exclude='*.pyc' --exclude=__pycache__ --owner=0 --group=0 --transform "s,^\.,bounce-$V," -czf "$R/bounce-$V-source.tar.gz" .
cd "$R"; sha256sum Bounce_*.deb bounce-*-source.tar.gz > SHA256SUMS; cat SHA256SUMS; echo RELEASE_OK
