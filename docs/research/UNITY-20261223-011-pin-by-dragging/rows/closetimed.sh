#!/bin/bash
# closetimed.sh GAP... - guest: double click on the Dash's own close button over a maximized window, in three cases each: open (the Dash as it opens), field (its search field clicked before), drag (UXTerm dragged onto the launcher before).
# Both clicks come from one xdotool. press-press and release-press are read from the X server's own times (xinput, raw events). Protected is a second press within 400 ms after the button has closed the Dash, which it does at the first release
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
exec 9> /run/user/1000/rows.lock; flock -n 9 || { echo "NOT STARTED"; exit 1; }
S=com.canonical.Unity.Launcher; F="$(gsettings get $S favorites)"; L=~/rows/log/closet.txt; X=~/rows/log/closet-x.txt; : > $L; C=$(pidof compiz)
echo "$(date -u +%FT%TZ) unity $(dpkg-query -W -f '${Version}' unity | sed 's/.*+//'), nux $(dpkg-query -W -f '${Version}' libnux-4.0-0 | sed 's/.*+//'), shell $(md5sum /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8), load $(cut -d' ' -f1 /proc/loadavg)"
for g in "$@"; do for c in open field drag; do
  python3 ~/rows/button.py $L > /dev/null 2>&1 9>&- & BP=$!; sleep 2.5; w=$(xdotool search --name '^row button$' | tail -1); xdotool windowactivate --sync $w; sleep 0.3; xdotool key ctrl+super+Up; sleep 1.5
  bash ~/rows/open.sh xterm > /dev/null; note=""
  case $c in
  field) xdotool mousemove 200 103; sleep 0.3; xdotool click --delay 0 1; sleep 1.2;;
  drag) xdotool mousemove 246 418; sleep 0.5; xdotool mousedown 1; sleep 0.25; for i in $(seq 1 15); do xdotool mousemove $((246 - 214 * i / 15)) $((418 - 190 * i / 15)); sleep 0.025; done; for i in 1 2 3 4; do xdotool mousemove 32 $((228 + i % 2)); sleep 0.1; done; xdotool mouseup 1; sleep 1.5
    note=", pinned: $(diff <(echo "$F" | tr ',' '\n') <(gsettings get $S favorites | tr ',' '\n') | grep -c '^>')";;
  esac
  xdotool mousemove 15 15; sleep 0.6; stdbuf -oL xinput test-xi2 --root > $X 2>&1 9>&- & XP=$!; sleep 0.6
  xdotool click --delay 0 1 sleep $g click --delay 0 1; sleep 2; kill $XP
  t=$(awk '/RawButtonPress/{p="P"} /RawButtonRelease/{p="R"} /^EVENT/ && !/RawButton/{p=""} p && /time:/{print p, $2; p=""}' $X | sort -u -k1,1 -k2,2n | sort -k2,2n | awk '{a[NR]=$2; k=k $1} END{print k, a[3]-a[1], a[3]-a[2]}')
  kill -0 $BP 2>/dev/null && r="window kept" || r="WINDOW CLOSED"; echo "$c, asked $g s: events ${t%% *}, press to press $(echo $t | cut -d' ' -f2) ms, release to press $(echo $t | cut -d' ' -f3) ms: $r$note"
  kill $BP 2>/dev/null; xdotool key Escape; sleep 0.3; xdotool key Escape; sleep 0.5; [ $c = drag ] && { gsettings set $S favorites "$F"; sleep 1; }
done; done
echo "compiz $(pidof compiz), was $C; crash files $(ls /var/crash | wc -l); favourites $([ "$(gsettings get $S favorites)" = "$F" ] && echo as before || echo CHANGED)"; echo CLOSE-END
