#!/bin/bash
# assert.sh TAG - test machine, as mike (UNITY-20261223-002, A6d): when does the indicator log the g_menu_remove assertion?
# Steps with epoch times: test player starts, Rhythmbox starts, test player quits, Rhythmbox quits. The menu's player
# sections are dumped after each step (items without a label are shown by their type). Restores the player list.
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C
D=/home/mike/p1223; A=/home/mike/.local/share/applications; G="gsettings get com.canonical.indicator.sound interested-media-players"
K=$($G); a=$(date +%s.%N); echo "$1 indicator $(dpkg-query -W -f '${Version}' indicator-sound) pid $(pidof indicator-sound-service); key before: $K"
mkdir -p $A; printf '[Desktop Entry]\nType=Application\nName=p1223 test player\nExec=/bin/true\nIcon=audio-x-generic\nCategories=AudioVideo;Audio;Player;\n' > $A/p1223player.desktop
menu() { python3 $D/menudump.py | grep -vE "indicator.(mute|volume|mic-volume|root|desktop-settings)|play-playlist" | sed 's/^/       /'; }
step() { echo "  $(date +%s.%N) step: $1" | tee -a $D/$TAG.steps; }
TAG=$1; : > $D/$TAG.steps
step "test player starts"; python3 $D/testplayer.py > /dev/null 2>&1 & P=$!; sleep 5; menu
step "Rhythmbox starts"; systemd-run --user --quiet --collect --unit p1223-rb -E DISPLAY=:0 -E XAUTHORITY=/home/mike/.Xauthority rhythmbox
for i in $(seq 100); do busctl --user list --no-legend | grep -q "MediaPlayer2.rhythmbox" && break; sleep 0.2; done; sleep 6; menu
step "test player quits"; kill $P; sleep 4; menu
step "Rhythmbox quits"; rhythmbox-client --quit; sleep 4; menu
step "end"
echo "  steps and the indicator's journal lines in time order:"
{ sed 's/^  //' $D/$TAG.steps; journalctl --no-pager -o short-unix --since @${a%.*} _UID=1000 _COMM=indicator-sound | awk '{t=$1; $1=$2=$3=""; print t " JOURNAL" $0}'; } | sort -n | cut -c1-170 | sed 's/^/    /'
rm -f $A/p1223player.desktop; gsettings set com.canonical.indicator.sound interested-media-players "$K"; sleep 1; echo "  key restored: $($G)"
