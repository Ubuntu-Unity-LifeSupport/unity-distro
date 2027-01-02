#!/bin/bash
# snap.sh REV - target: firefox goes to a revision that is already there (the same steps as an automatic refresh, no download); how long is its desktop file away, and is its pin still in the list
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; F=/var/lib/snapd/desktop/applications/firefox_firefox.desktop
fav() { bash s.sh gsettings get com.canonical.Unity.Launcher favorites | tr -d "'[] " | sed 's/application:\/\///g; s/unity:\/\///g; s/\.desktop//g'; }
echo "== $(date -u +%T) firefox to $1, plugin $(sha256sum < /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8) compiz $(ps -C compiz -o pid= | tr -d ' ')"; echo "before: $(fav)"
(t=""; for i in $(seq 1200); do [ -e $F ] && s=there || s=GONE; [ "$s" = "$t" ] || { echo "$(date -u +%T.%N | cut -c1-10) desktop file $s, inode $(stat -c %i $F 2>/dev/null)"; t=$s; }; sleep 0.1; done) > snap-watch.txt & w=$!
S snap revert firefox --revision="$1"; sleep 15; kill $w; cat snap-watch.txt; echo "after: $(fav)"; echo "$(date -u +%T) $(snap list firefox | tail -1)"
