#!/bin/bash
# Installs the .deb over SSH. Usage: ./install.sh <phone ip> [file.deb]
set -eo pipefail
. "$(dirname "$0")/env.sh"; [ -n "$1" ] || { echo "usage: ./install.sh <phone ip> [file.deb]"; exit 1; }
F=${2:-$(ls -t "$D"/release/Bounce_*.deb "$P"/Bounce_*.deb 2>/dev/null | head -1)}; echo "installing $F"
ssh -o ConnectTimeout=12 "root@$1" 'cat > /var/root/bounce.deb && dpkg -i /var/root/bounce.deb; rm -f /var/root/bounce.deb; sleep 2; /usr/local/bin/bounce status' < "$F"
