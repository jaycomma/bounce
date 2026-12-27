#!/bin/bash
# Builds the service and command line tool.
set -eo pipefail
. "$(dirname "$0")/env.sh"
rm -rf "$P/daemon"; cp -r "$D/src/daemon" "$P/daemon"; cd "$P/daemon"
cp /etc/ssl/certs/ca-certificates.crt roots.pem # iOS 14 aborts in Go's system certificate check, so the roots are built in
export GOOS=ios GOARCH=arm64 CGO_ENABLED=1 CC="$P/ios14-clang"
go vet .
go build -buildvcs=false -trimpath -ldflags="-s -w" -o "$P/bin/bounce" .
echo DAEMON_OK
