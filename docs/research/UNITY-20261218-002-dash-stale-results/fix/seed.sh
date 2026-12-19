#!/bin/bash
# seed.sh - UNITY-20261218-002 on target2 (as mike over ssh), in a warm session: give the home page real recent apps, the
# way a user does. Each app in APPS (default: pluma mate-calc) is launched from the dash: Super, type its name, wait
# 4 s for the results, Return. After 6 s the new process is checked and the app is closed with SIGTERM. Then the dash is
# opened on the home page and photographed (/var/tmp/.t1218/seed-home.png), and the zeitgeist events for the apps are
# counted.
set -u
APPS=${APPS:-pluma mate-calc}
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=') LC_ALL=C
mkdir -p /var/tmp/.t1218
echo "== seed $(date -u +%FT%TZ) boot $(uptime -s); unity $(dpkg-query -W -f='${Version}' unity); apps: $APPS"
for a in $APPS; do
  before=$(pgrep -u mike -x "$a" | tr '\n' ' ')
  xdotool key super; sleep 2; xdotool type --delay 80 "$a"; sleep 4; xdotool key Return; sleep 6
  new=$(comm -13 <(echo "$before" | tr ' ' '\n' | sort) <(pgrep -u mike -x "$a" | sort) | head -1)
  echo "  $a: $([ -n "$new" ] && echo "launched $new" || echo 'NOT launched')"
  [ -n "$new" ] && kill -TERM $new; sleep 2
done
xdotool key super; sleep 4; gnome-screenshot -f /var/tmp/.t1218/seed-home.png 2>/dev/null; xdotool key Escape; sleep 1
for a in $APPS; do
  echo "  zeitgeist events naming $a.desktop: $(sqlite3 ~/.local/share/zeitgeist/activity.sqlite "select count(*) from event e join uri u on e.subj_id=u.id where u.value like '%$a.desktop'" 2>/dev/null || echo '?')"
done
