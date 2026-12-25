#!/bin/bash
# players.sh TAG - test machine, as mike, session open and unlocked (UNITY-20261223-002): the sound menu with real players.
# 1. Rhythmbox started: the menu and its playlists. 2. A new playlist made in Rhythmbox (Ctrl+N, Enter): does the menu
# follow the player's PlaylistCount? 3. VLC started as a second player, then Rhythmbox quit: what does the indicator log?
# Restores the indicator's list of players at the end.
S() { echo 2020 | sudo -S -p "" "$@"; }
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C
D=/home/mike/p1223; G="gsettings get com.canonical.indicator.sound interested-media-players"
K=$($G); a=$(date +%s); echo "$1 indicator pid $(pidof indicator-sound-service); players key before: $K"
count() { gdbus call --session --dest org.mpris.MediaPlayer2.rhythmbox --object-path /org/mpris/MediaPlayer2 --method org.freedesktop.DBus.Properties.Get org.mpris.MediaPlayer2.Playlists PlaylistCount 2>&1 | tr -d '\n'; }
menu() { python3 $D/menudump.py | grep -vE "indicator.(mute|volume|mic-volume|root|desktop-settings)" | sed 's/^/     /'; }
systemd-run --user --quiet --collect --unit p1223-rb -E DISPLAY=:0 -E XAUTHORITY=/home/mike/.Xauthority rhythmbox
for i in $(seq 100); do busctl --user list --no-legend | grep -q "MediaPlayer2.rhythmbox" && break; sleep 0.2; done; sleep 6
echo "  1. Rhythmbox runs; its PlaylistCount: $(count); menu:"; menu
S python3 $D/ctrln.py; sleep 4
echo "  2. after Ctrl+N, Enter in Rhythmbox; its PlaylistCount: $(count); menu:"; menu
systemd-run --user --quiet --collect --unit p1223-vlc -E DISPLAY=:0 -E XAUTHORITY=/home/mike/.Xauthority vlc
for i in $(seq 100); do busctl --user list --no-legend | grep -q "MediaPlayer2.vlc" && break; sleep 0.2; done; sleep 5
echo "  3. VLC runs as well; menu:"; menu
b=$(date +%s); rhythmbox-client --quit; sleep 4
echo "  4. Rhythmbox quit; menu:"; menu
systemctl --user stop p1223-vlc.service 2>/dev/null; sleep 3
echo "  5. VLC stopped; menu:"; menu
echo "  indicator's journal lines since the start (since Rhythmbox quit marked *):"
journalctl --no-pager -o short-unix --since @$a _UID=1000 _COMM=indicator-sound | awk -v b=$b '{m=($1>=b)?"*":" "; $1=$2=$3=""; print "    " m $0}' | cut -c1-200
gsettings set com.canonical.indicator.sound interested-media-players "$K"; echo "  players key restored: $($G); indicator pid now $(pidof indicator-sound-service)"
