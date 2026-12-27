#!/bin/bash
# Builds the service and the app and packs everything into a .deb in the work folder. Run build_core.sh once before.
set -eo pipefail
. "$(dirname "$0")/env.sh"; K="$D/src/pkg"; S="$P/deb"; L="$TC/ldid"; export SNAP
[ -s "$P/bin/bounce-core" ] || { echo "run build_core.sh first"; exit 1; }
rm -rf "$P/bin/bounce" "$P/bin/Bounce" "$S"
bash "$D/build_daemon.sh" > "$P/daemon.log" 2>&1 & A=$!
bash "$D/build_app.sh" > "$P/app.log" 2>&1 & B=$!
wait $A || { cat "$P/daemon.log"; exit 1; }; wait $B || { cat "$P/app.log"; exit 1; }
A=$S/Applications/Bounce.app; mkdir -p $S/DEBIAN $A $S/usr/local/bin $S/usr/local/libexec $S/usr/local/share/doc/bounce $S/Library/LaunchDaemons
cp "$K/DEBIAN/"* $S/DEBIAN/
cp "$P/bin/Bounce" "$K/Info.plist" "$K/icons/"AppIcon*.png "$K/icons/"cricket*.png $A/; cp -r "$D/src/web" $A/web
cp "$P/bin/bounce" $S/usr/local/bin/bounce; cp "$P/bin/bounce-core" $S/usr/local/libexec/; cp "$K/com.bouncetweak.bounce.plist" $S/Library/LaunchDaemons/
cp "$D/LICENSE" "$D/NOTICE" $S/usr/local/share/doc/bounce/
"$L" -S"$K/app.ent" $A/Bounce; "$L" -S"$D/src/daemon.ent" $S/usr/local/bin/bounce; "$L" -S"$D/src/core.ent" $S/usr/local/libexec/bounce-core
find $S -type d -exec chmod 755 {} +; find $S -type f -exec chmod 644 {} +
chmod 755 $S/DEBIAN/postinst $S/DEBIAN/prerm $A/Bounce $S/usr/local/bin/bounce $S/usr/local/libexec/bounce-core
F="$P/Bounce_$(sed -n 's/^Version: //p' "$K/DEBIAN/control")_iphoneos-arm.deb"
fakeroot sh -c "chown -R 0:0 $S; dpkg-deb -Zxz -z${XZ:-9} -b $S $F"; echo PKG_OK
