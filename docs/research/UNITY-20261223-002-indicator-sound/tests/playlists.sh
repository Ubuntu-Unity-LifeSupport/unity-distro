#!/bin/bash
# playlists.sh TAG - test machine, as mike, session open (UNITY-20261223-002, A6b): does the sound menu follow a player
# that changes its playlists while it runs? Uses testplayer.py (ordinary MPRIS service) with a desktop file in the
# user's directory: 2 lists, +1, +1, none; then the player quits and starts again, twice, and adds a list each time.
# Removes the desktop file and restores the indicator's player list at the end.
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C
D=/home/mike/p1223; A=/home/mike/.local/share/applications; G="gsettings get com.canonical.indicator.sound interested-media-players"
K=$($G); a=$(date +%s); echo "$1 indicator $(dpkg-query -W -f '${Version}' indicator-sound) pid $(pidof indicator-sound-service); key before: $K"
mkdir -p $A; printf '[Desktop Entry]\nType=Application\nName=p1223 test player\nExec=/bin/true\nIcon=audio-x-generic\nCategories=AudioVideo;Audio;Player;\n' > $A/p1223player.desktop
menu() { echo "     lists in the menu: $(python3 $D/menudump.py | grep -c "Test list"); submenu: $(python3 $D/menudump.py | grep -A4 p1223 | grep -c '\[\]$')"; }
start() { python3 $D/testplayer.py >> $D/$1.player 2>&1 & P=$!; sleep 5; }
: > $D/$1.player
start $1; echo "  1. player runs with 2 playlists"; menu
kill -USR1 $P; sleep 4; echo "  2. player announced PlaylistCount 3"; menu
kill -USR1 $P; sleep 4; echo "  3. player announced PlaylistCount 4"; menu
kill -USR2 $P; sleep 4; echo "  4. player announced PlaylistCount 0"; menu
for r in 1 2; do
  kill $P; sleep 3; echo "  5.$r player quit"; menu
  start $1; echo "  6.$r player started again with 2 playlists"; menu
  kill -USR1 $P; sleep 4; echo "  7.$r player announced PlaylistCount 3"; menu
done
kill $P; sleep 3
echo "  indicator's journal lines:"; journalctl --no-pager -o cat --since @$a _UID=1000 _COMM=indicator-sound | sort | uniq -c | sed 's/^/     /' | cut -c1-180
rm -f $A/p1223player.desktop; gsettings set com.canonical.indicator.sound interested-media-players "$K"; sleep 1; echo "  key restored: $($G); indicator pid $(pidof indicator-sound-service)"
