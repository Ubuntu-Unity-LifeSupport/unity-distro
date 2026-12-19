#!/bin/bash
# stale.sh TAG [Q] [W] - UNITY-20261218-002 on target2 (as mike over ssh), once per cold boot (or in a warm session with
# WARM=1): the session's first dash search while the home page shows recent apps. Waits until Unity has finished
# starting (compiz's "DBus name lost 'com.canonical.Unity'") plus 1 s, unless WARM=1. Then: Super, wait W s on the home
# page (default 2), type QUERY (env, default "xterm"), wait Q s (default 0.2), Return; 10 s later, list the new processes of xterm and of the
# recent apps (pluma, mate-calc, gnome-terminal), then close those it started. Passive observers:
#   - dbus-monitor (session bus) on com.canonical.Unity.Scope and .ScopeChannel: Search/Activate calls and replies with
#     dbus-monitor's own time= stamps (~/p1/TAG-dbus.txt);
#   - wall-clock times of Super, typing, Return and the check, in the same clock (date +%s.%N);
#   - screenshots of the home page before typing, just before Return, and 10 s after (/var/tmp/.t1218/TAG-*.png).
# KILLLOADER=1: see below. The dash is closed with Escape at the end if it is still open.
set -u
QUERY=${QUERY:-xterm}
TAG=${1:?tag}; Q=${2:-0.2}; W=${3:-2}
APPS="xterm pluma mate-calc gnome-terminal-"
until cp=$(pgrep -u mike -x compiz | head -1) && [ -n "$cp" ] && [ "$(ps -o etimes= -p $cp | tr -d ' ')" -ge 20 ]; do sleep 0.5; done
if [ "${WARM:-0}" != 1 ]; then
  until journalctl --user -b --no-pager | grep -q "DBus name lost .com.canonical.Unity."; do sleep 0.5; done; sleep 1
fi
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=') LC_ALL=C
O=/home/mike/p1; S=/var/tmp/.t1218; mkdir -p $S
now() { date +%s.%N | cut -c1-14; }
procs() { for a in $APPS; do for p in $(pgrep -u mike -x "$a"); do echo "$a:$p"; done; done | sort; }
dbus-monitor --session --monitor "interface='com.canonical.Unity.Scope'" "interface='com.canonical.Unity.ScopeChannel'" "type='method_return'" "type='error'" > $O/$TAG-dbus.txt 2>&1 &
M=$!; sleep 0.3
echo "== stale $TAG $(date -u +%FT%TZ) boot $(uptime -s) (local); compiz $cp age $(ps -o etimes= -p $cp | tr -d ' ') s; unity $(dpkg-query -W -f='${Version}' unity); QUERY $QUERY Q $Q W $W WARM ${WARM:-0}; loader scopes $(pgrep -u mike -x unity-scope-loa | tr "\n" " "); NTP $(timedatectl show -p NTPSynchronized --value)"
before=$(procs)
ts=$(now); xdotool key super; sleep $W
gnome-screenshot -f $S/$TAG-home.png 2>/dev/null
# KILLLOADER=1 (test-only): with the dash open, stop the Applications scope loader by its exact PID, so that the search for
# QUERY has to D-Bus-activate it again (with setdelay.sh in effect, N s late), as after libunity's idle exit of loader scopes.
if [ "${KILLLOADER:-0}" = 1 ]; then L=$(pgrep -u mike -x unity-scope-loa); [ -n "$L" ] && kill -TERM $L; sleep 1; echo "  test-only: loader $L stopped at $(now), left: $(pgrep -u mike -x unity-scope-loa || echo none)"; fi
tt=$(now); xdotool type --delay 80 "$QUERY"; te=$(now); sleep $Q
gnome-screenshot -f $S/$TAG-pre.png 2>/dev/null &
tr=$(now); xdotool key Return; sleep 10
tc=$(now); gnome-screenshot -f $S/$TAG-post.png 2>/dev/null
new=$(comm -13 <(echo "$before") <(procs) | tr '\n' ' ')
kill $M 2>/dev/null
echo "  Super $ts, typing $tt-$te, Return $tr, check $tc (epoch s)"
echo "  result: new processes: ${new:-NONE}"
for x in $new; do kill -TERM ${x#*:} 2>/dev/null; done
dashv() { local w x; w=$(xdotool search --name '^unity-dash$' 2>/dev/null | head -1); x=$(xdotool getwindowgeometry $w 2>/dev/null | awk '/Position/{split($2,a,","); print a[1]}'); [ -n "$x" ] && [ "$x" -ge 0 ] && echo open || echo closed; }  # the hidden dash stays mapped, moved off screen
sleep 1; echo "  dash at the end: $(dashv)"; [ "$(dashv)" = open ] && xdotool key Escape
