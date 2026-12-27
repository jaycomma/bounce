#!/bin/bash
# Builds the engine: sing-box 1.14.10 with the two patches in patches/, for iOS 14.
# Downloads the official source, or takes it from a local clone: SRC=/path/to/sing-box ./build_core.sh
set -eo pipefail
. "$(dirname "$0")/env.sh"
COMMIT=b6687472371b340a3eb800beeba34d899c5df659 # tag v1.14.10
TUN=v0.9.7-0.20261215065133-72d5a0b1f096
if [ ! -f "$P/core/.patched" ]; then
  rm -rf "$P/core" "$P/sing-tun"
  git init -q "$P/core"; cd "$P/core"
  git fetch -q --depth 1 "${SRC:-https://github.com/SagerNet/sing-box.git}" $COMMIT
  git -c core.autocrlf=false checkout -q $COMMIT
  patch -p1 < "$D/patches/sing-box.patch"
  cp -r "$(go mod download -json github.com/sagernet/sing-tun@$TUN | sed -n 's/^\t"Dir": "\(.*\)",$/\1/p')" "$P/sing-tun"; chmod -R u+w "$P/sing-tun"
  patch -d "$P/sing-tun" -p1 < "$D/patches/sing-tun.patch"
  go mod edit -replace github.com/sagernet/sing-tun=../sing-tun
  touch .patched
fi
cd "$P/core"
GOOS=ios GOARCH=arm64 CGO_ENABLED=1 CC="$P/ios14-clang" GOFLAGS=-mod=mod go build -buildvcs=false -tags=with_gvisor,with_clash_api -trimpath \
  -ldflags="-s -w -X github.com/sagernet/sing-box/constant.Version=1.14.10-ios14" -o "$P/bin/bounce-core" ./cmd/sing-box
ls -la "$P/bin/bounce-core"; echo CORE_OK
