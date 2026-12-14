#!/bin/bash
# install.sh - install the gated build's libgtk-nocsd0 deb on target2 (as mike over ssh) and record its hashes.
set -u
DEB=/home/mike/p1/libgtk-nocsd0_4.8-1+unity7_amd64.deb
echo "== install $(date -u +%FT%TZ)"
sha256sum "$DEB"
sudo dpkg -i "$DEB" > /home/mike/p1/dpkg-i.log 2>&1; echo "dpkg -i rc=$?"
dpkg-query -W libgtk-nocsd0
sudo dpkg -V libgtk-nocsd0; echo "dpkg -V rc=$?"
sha256sum /usr/lib/x86_64-linux-gnu/libgtk-nocsd.so.0
