#!/bin/bash
# assert2.sh TAG - test machine, as mike (UNITY-20261223-002, A6d): the assertion's condition.
# VLC runs and is stopped (it becomes the last player), the indicator is restarted (a fresh session does the same),
# then another player (our test player) starts and quits. Steps with epoch times, menu after each, journal in order.
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C
D=/home/mike/p1223; A=/home/mike/.local/share/applications; G="gsettings get com.canonical.indicator.sound interested-media-players"
TAG=$1; : > $D/$TAG.steps; K=$($G); a=$(date +%s)
mkdir -p $A; printf '[Desktop Entry]\nType=Application\nName=p1223 test player\nExec=/bin/true\nIcon=audio-x-generic\nCategories=AudioVideo;Audio;Player;\n' > $A/p1223player.desktop
menu() { python3 $D/menudump.py | grep -vE "indicator.(mute|volume|mic-volume|root|desktop-settings)|play-playlist|^ *\(section\)" | sed 's/^/       /'; }
step() { echo "  $(date +%s.%N) step: $1" | tee -a $D/$TAG.steps; }
echo "$TAG indicator $(dpkg-query -W -f '${Version}' indicator-sound); key before: $K"
step "VLC starts"; systemd-run --user --quiet --collect --unit p1223-vlc -E DISPLAY=:0 -E XAUTHORITY=/home/mike/.Xauthority vlc
for i in $(seq 100); do busctl --user list --no-legend | grep -q "MediaPlayer2.vlc" && break; sleep 0.2; done; sleep 4; menu
step "VLC stopped"; systemctl --user stop p1223-vlc.service; sleep 3; menu
step "indicator restarted"; systemctl --user restart indicator-sound.service; sleep 5; echo "       pid $(pidof indicator-sound-service)"; menu
step "test player starts"; python3 $D/testplayer.py > /dev/null 2>&1 & P=$!; sleep 5; menu
step "test player quits"; kill $P; sleep 4; menu
step "end"
echo "  steps and the indicator's journal lines in time order:"
{ sed 's/^  //' $D/$TAG.steps; journalctl --no-pager -o short-unix --since @$a _UID=1000 _COMM=indicator-sound | grep -v "pulse/dbus-socket" | awk '$1 ~ /^[0-9]/{t=$1; $1=$2=$3=""; print t " JOURNAL" $0}'; } | sort -n | cut -c1-170 | sed 's/^/    /'
rm -f $A/p1223player.desktop; gsettings set com.canonical.indicator.sound interested-media-players "$K"; sleep 1; echo "  key restored: $($G)"
