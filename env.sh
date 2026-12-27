# Paths used by the build scripts. Set any of these in the environment to change them.
D="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
P=${BOUNCE_BUILD:-$HOME/bounce-build}       # work folder, created if missing
THEOS=${THEOS:-$HOME/theos}                 # https://theos.dev, for its clang and ldid
SDK=${SDK:-$THEOS/sdks/iPhoneOS16.5.sdk}
TC=${TC:-$THEOS/toolchain/linux/iphone/bin}
[ -x "$HOME/tools/go/bin/go" ] && PATH="$HOME/tools/go/bin:$PATH" # otherwise go 1.26 or newer from PATH
export PATH GOTOOLCHAIN=local
mkdir -p "$P/bin"
cat > "$P/ios14-clang" <<EOS
#!/bin/sh
exec "$TC/clang" -target arm64-apple-ios14.0 -isysroot "$SDK" "\$@"
EOS
chmod +x "$P/ios14-clang"
