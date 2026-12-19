#!/bin/bash
# dashtest.sh TAG [AGE] [Q] - UNITY-20261215-004 on target2 (as mike over ssh), once per cold boot: the session's first
# dash search. When compiz is AGE s old (default 20), press Super, wait 2 s, type "xterm", wait Q s (default 0.2), press
# Return, then 10 s later look for a new xterm process. Passive observers:
#   - dbus-monitor (session bus) for the scopes' interfaces com.canonical.Unity.Scope and
#     com.canonical.Unity.ScopeChannel: Search/Activate calls and their replies, with dbus-monitor's own time= stamps
#     (~/p1/TAG-dbus.txt);
#   - wall-clock times of Super, the typing, Return and the check, in the same clock (date +%s.%N);
#   - unity-dash window visibility before and after Return, screenshots just before Return and 10 s after;
#   - the journal: compiz's "DBus name lost 'com.canonical.Unity'" (Unity finished starting), scope daemons starting,
#     DashView/ScopeView lines.
# The dash is left as it is after the check (Escape only if it is open, so a second Super does not close it).
set -u
TAG=${1:?tag}; AGE=${2:-20}; Q=${3:-0.2}
until cp=$(pgrep -u mike -x compiz | head -1) && [ -n "$cp" ] && [ "$(ps -o etimes= -p $cp | tr -d ' ')" -ge "$AGE" ]; do sleep 0.5; done
# READY=1: also wait until Unity has finished starting (compiz's "DBus name lost 'com.canonical.Unity'"), plus 1 s, so a
# run measures (b) and not the startup limit (a).
if [ "${READY:-0}" = 1 ]; then
  until journalctl --user -b --no-pager | grep -q "DBus name lost .com.canonical.Unity."; do sleep 0.5; done; sleep 1
fi
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=') LC_ALL=C
O=/home/mike/p1; mkdir -p /var/tmp/.t1215s
now() { date +%s.%N | cut -c1-14; }
dashv() { local w x; w=$(xdotool search --name '^unity-dash$' 2>/dev/null | head -1); x=$(xdotool getwindowgeometry $w 2>/dev/null | awk '/Position/{split($2,a,","); print a[1]}'); [ -n "$x" ] && [ "$x" -ge 0 ] && echo open || echo closed; }  # the hidden dash stays mapped, moved off screen
dbus-monitor --session --monitor "interface='com.canonical.Unity.Scope'" "interface='com.canonical.Unity.ScopeChannel'" "type='method_return'" "type='error'" > $O/$TAG-dbus.txt 2>&1 &
M=$!; sleep 0.3
echo "== dashtest $TAG $(date -u +%FT%TZ) boot $(uptime -s) (local); compiz $cp age $(ps -o etimes= -p $cp | tr -d ' ') s; unity $(dpkg-query -W -f='${Version}' unity); Q $Q; NTP $(timedatectl show -p NTPSynchronized --value)"
before=$(pgrep -u mike -x xterm | tr '\n' ' ')
ts=$(now); xdotool key super; sleep 2
tt=$(now); xdotool type --delay 80 xterm; te=$(now); sleep $Q
gnome-screenshot -f /var/tmp/.t1215s/$TAG-pre.png 2>/dev/null &
d1=$(dashv); tr=$(now); xdotool key Return; sleep 10
d2=$(dashv); tc=$(now); gnome-screenshot -f /var/tmp/.t1215s/$TAG-post.png 2>/dev/null
new=$(comm -13 <(echo "$before" | tr ' ' '\n' | sort) <(pgrep -u mike -x xterm | sort) | head -1)
# MON=N keeps the D-Bus capture N s longer (the deadline run, C6), then counts xterms again.
[ "${MON:-0}" -gt 0 ] && { sleep $MON; gnome-screenshot -f /var/tmp/.t1215s/$TAG-late.png 2>/dev/null; echo "  late screenshot $(date +%s.%N | cut -c1-14)"; echo "  after $MON s more: new xterm $(comm -13 <(echo \"$before\" | tr ' ' '\n' | sort) <(pgrep -u mike -x xterm | sort) | grep -c .)"; }
kill $M 2>/dev/null
echo "  Super $ts, typing $tt-$te, Return $tr, check $tc (epoch s)"
echo "  dash before Return $d1, after $d2; active '$(xdotool getactivewindow getwindowname 2>/dev/null)'; result: $([ -n "$new" ] && echo "launched xterm $new at $(ps -o lstart= -p $new)" || echo 'NO PROCESS')"
echo "  scope traffic (dbus-monitor time=, member, sender/dest):"
grep -E 'member=(Search|Activate|PushResults|SetView|OpenChannel|CloseChannel)|^method return|^error' $O/$TAG-dbus.txt | grep -oE 'time=[0-9.]+|member=[A-Za-z]+|reply_serial=[0-9]+|serial=[0-9]+|sender=[^ ]+|destination=[^ ;]+|path=[^;]+|error_name=[^ ]+' | paste -sd' ' | sed 's/ time=/\n    time=/g' | grep -E 'member=(Search|Activate|OpenChannel)|reply_serial' | head -60
[ "$d2" = open ] && { xdotool key Escape; sleep 1; }
echo "  journal (monotonic):"
journalctl --user -b --no-pager -o short-unix | grep -E "DBus name lost .com.canonical.Unity.|Started .*scope|unity-scope|DashView|ScopeView|Unable to launch|Started app-gnome-" | sed 's/^/    /' | tail -30
