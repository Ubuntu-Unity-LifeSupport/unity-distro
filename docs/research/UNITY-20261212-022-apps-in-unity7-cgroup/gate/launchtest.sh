#!/bin/bash
# launchtest.sh TAG - UNITY-20261212-022, C's check of the G3 launch failure, on target2 as mike over ssh, passive:
# as soon as compiz exists and is 20 s old (first launches right after login), launch writer, firefox and xterm from
# the dash as a user does. For each: whether the dash window is visible after typing (before Return) and after
# Return, the active window name, the new application process (or none) with its unit, and screenshots of the whole
# screen just before Return and, when no process appeared, after it. Screenshots go to /var/tmp/t022s under names
# without the search words, so they never show up as dash results of a later run. A dash left open is closed with Escape, so one failure does not shift the next
# keystrokes. Ends with the Unity/dash journal lines of this session about launching.
# AGE=N starts the launches when compiz is N s old instead of 20 s.
# With LOAD=1, two busy loops (one per guest CPU) run for 60 s from the first launch, to imitate the busy first
# minutes of a session (the failures so far came on slow boots).
# With QUICK=1, Return follows the typing of the first name after 0.2 s instead of 3 s, so it lands while the first
# search of the session (scope daemons starting) is still running: the case where DashView's 300 ms activate timer has
# run out before results exist.
set -u
TAG=$1
until cp=$(pgrep -u mike -x compiz | head -1) && [ -n "$cp" ] && [ "$(ps -o etimes= -p $cp)" -ge "${AGE:-20}" ]; do sleep 1; done
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
t0=$(cut -d' ' -f1 /proc/uptime)
echo "== launchtest $TAG $(date -u +%FT%TZ) boot $(uptime -s): compiz $cp age $(ps -o etimes= -p $cp | tr -d ' ') s; unity $(dpkg-query -W -f='${Version}' unity); uptime $t0"
dashv() { xdotool search --onlyvisible --name '^unity-dash$' > /dev/null 2>&1 && echo open || echo closed; }
unit() { sed -n 's|^0::.*/||p' /proc/$1/cgroup 2>/dev/null; }
[ "${LOAD:-0}" = 1 ] && { for i in 1 2; do timeout 60 sh -c 'while :; do :; done' & done; echo "   load: 2 busy loops for 60 s"; }
fail=0; S=/var/tmp/t022s; mkdir -p $S; n=0
for app in writer:soffice.bin firefox:firefox xterm:xterm; do
  q=${app%%:*}; pn=${app##*:}
  before=$(pgrep -u mike -x "$pn" | tr '\n' ' ')
  xdotool key super; sleep 2; xdotool type --delay 80 "$q"; if [ "${QUICK:-0}" = 1 ] && [ $n = 0 ]; then sleep 0.2; else sleep 3; fi
  [ "${QUICK:-0}" = 1 ] && [ $n = 0 ] || gnome-screenshot -f $S/$TAG-$((n+1))-pre.png 2>/dev/null; n=$((n+1))
  d1=$(dashv); t=$(cut -d' ' -f1 /proc/uptime); xdotool key Return; sleep 10
  d2=$(dashv); now=$(pgrep -u mike -x "$pn" | tr '\n' ' ')
  new=$(comm -13 <(echo "$before" | tr ' ' '\n' | sort) <(echo "$now" | tr ' ' '\n' | sort) | head -1)
  if [ -n "$new" ]; then r="launched $pn $new in $(unit $new)"; else r="NO PROCESS"; fail=$((fail+1)); gnome-screenshot -f $S/$TAG-$n-post.png 2>/dev/null; fi
  echo "   $q: Return at uptime $t; dash before Return $d1, after $d2; active '$(xdotool getactivewindow getwindowname 2>/dev/null)'; $r"
  [ "$d2" = open ] && { xdotool key Escape; sleep 3; }
done
echo "-- failures: $fail"
journalctl --user -b --no-pager -o short-monotonic | grep -E "Unable to launch|applaunchcontext|ApplicationStarter|DashView|Started app-gnome-|DBus name lost .com.canonical.Unity.|Scope.Home" | sed 's/^/   /'
