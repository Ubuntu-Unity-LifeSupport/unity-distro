#!/bin/bash
# warm.sh DELAY - UNITY-20261215-004 on target2 (as mike over ssh), regression and pending-Return cases on a running
# session. A test-only copy of the Applications scope's D-Bus service file in ~/.local/share/dbus-1/services delays the
# scope's start by DELAY s (default 3). Before each "pending" case the scope daemon is stopped, so the next dash search
# re-activates it through D-Bus and its results arrive DELAY s later: a Return 0.2 s after typing is then pending.
# For each case: the keys sent, then after WAIT s the number of new xterm processes (a launch = 1), the dash state.
# Every new xterm is closed after the case. Passive towards Unity: only keys and clicks a user would send.
set -u
DELAY=${1:-3}
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=') LC_ALL=C
O=/home/mike/.local/share/dbus-1/services; mkdir -p $O
SVC=/usr/share/dbus-1/services/unity-scope-applications.service
EXEC=$(sed -n 's/^Exec=//p' $SVC)
printf '%s\n' '[D-BUS Service]' 'Name=com.canonical.Unity.Scope.Applications' "Exec=/bin/sh -c 'sleep $DELAY; exec $EXEC'" > $O/unity-scope-applications.service
gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.ReloadConfig > /dev/null
dashv() { local w x; w=$(xdotool search --name '^unity-dash$' 2>/dev/null | head -1); x=$(xdotool getwindowgeometry $w 2>/dev/null | awk '/Position/{split($2,a,","); print a[1]}'); [ -n "$x" ] && [ "$x" -ge 0 ] && echo open || echo closed; }  # the hidden dash stays mapped, moved off screen
xterms() { pgrep -u mike -x xterm | sort; }
# Stopping only the Applications scope leaves the home scope with a dead channel ("no results" until it reconnects),
# so the home scope and every scope loader are stopped: the next search re-activates them all, as the session's first
# search does.
stopscope() { local p; for p in $(pgrep -u mike -x unity-scope-hom) $(pgrep -u mike -x unity-scope-loa); do kill $p; done; sleep 2; }
R() { RT=$(date +%s.%N | cut -c1-14); xdotool key Return; }  # Return, with its time
closedash() { [ "$(dashv)" = open ] && { xdotool key Escape; sleep 0.5; [ "$(dashv)" = open ] && xdotool key Escape; sleep 1; }; true; }
run() {  # run NAME PENDING(yes|no) WAIT ACTIONS... ; ACTIONS are shell snippets run after typing
  local name=$1 pend=$2 wait=$3; shift 3
  [[ "$name" =~ ${CASES:-.} ]] || return 0  # CASES=regex runs only matching cases
  closedash; [ "$pend" = yes ] && stopscope
  local before=$(xterms) t0=$(date +%s.%N | cut -c1-14)
  dbus-monitor --session --monitor "interface='com.canonical.Unity.Scope'" "type='method_return'" > /home/mike/p1/W-$name-dbus.txt 2>&1 &
  local M=$!; sleep 0.3
  RT=""
  for a in "$@"; do eval "$a"; done
  sleep $wait
  kill $M 2>/dev/null
  mkdir -p /var/tmp/.t1215s; gnome-screenshot -f /var/tmp/.t1215s/W-$name.png 2>/dev/null
  local new=$(comm -13 <(echo "$before") <(xterms) | grep -c .)
  echo "  $name: pending-setup $pend, actions [$*], after ${wait} s: new xterm $new, dash $(dashv), start $t0, return ${RT:-none}"
  for p in $(comm -13 <(echo "$before") <(xterms)); do kill $p; done
  closedash; sleep 2
}
echo "== warm $(date -u +%FT%TZ) boot $(uptime -s); compiz age $(ps -o etimes= -p $cp | tr -d ' ') s; unity $(dpkg-query -W -f='${Version}' unity); scope start delay $DELAY s; override: $(sed -n 's/^Exec=//p' $O/unity-scope-applications.service)"
S='xdotool key super; sleep 1.5'
T='xdotool type --delay 60 xterm; sleep 0.2'
run W1-results-return          no  4 "$S" "$T" "sleep 2" "R"
run W13-arrows-then-return     no  4 "$S" "$T" "sleep 2" "xdotool key Down" "sleep 0.3" "R"
run W14-held-return            no  4 "$S" "$T" "sleep 2" "xdotool keydown Return" "sleep 1.5" "xdotool keyup Return"
run W15-fast-typing            no  4 "$S" "xdotool type --delay 15 xterm" "R"
run W16-alt-f2                 no  4 "xdotool key alt+F2" "sleep 1.5" "$T" "sleep 2" "R"
run W17-click-result           no  4 "$S" "$T" "sleep 2" "xdotool mousemove 137 225 click 1"
run W12-zero-results           no  8 "$S" "xdotool type --delay 60 xtermzz" "sleep 2" "R"
run W18-scope-browse           no  3 "$S" "xdotool key super+a" "sleep 1.5" "xdotool key Down Down Right" "sleep 1" "xdotool key ctrl+Tab" "sleep 1" "xdotool key Escape"
run W2-pending-finish          yes 8 "$S" "$T" "R"
run W3-pending-escape          yes 8 "$S" "$T" "R" "sleep 0.3" "xdotool key Escape"
run W4-pending-down            yes 8 "$S" "$T" "R" "sleep 0.3" "xdotool key Down"
run W5-pending-tab             yes 8 "$S" "$T" "R" "sleep 0.3" "xdotool key Tab"
run W6-pending-ctrl-tab        yes 8 "$S" "$T" "R" "sleep 0.3" "xdotool key ctrl+Tab"
run W7-pending-super-a         yes 8 "$S" "$T" "R" "sleep 0.3" "xdotool key super+a"
run W8-pending-shift           yes 8 "$S" "$T" "R" "sleep 0.3" "xdotool key Shift_L"
run W9-pending-close-reopen    yes 8 "$S" "$T" "R" "sleep 0.3" "xdotool key super" "sleep 1" "xdotool key super"
run W10-pending-click          yes 8 "$S" "$T" "R" "sleep 0.3" "xdotool mousemove 250 103 click 1"
run W11-pending-wheel          yes 8 "$S" "$T" "R" "sleep 0.3" "xdotool mousemove 640 500 click 5"
run W20-results-return-again          no  4 "$S" "$T" "sleep 2" "R"
echo "  W19-super-tap: closed->$(xdotool key super; sleep 1.5; dashv) ->$(xdotool key super; sleep 1.5; dashv)"
echo "  HUD:$(xdotool key alt; sleep 1.5; xdotool type --delay 60 xterm; sleep 1.5; xdotool search --onlyvisible --name 'unity-hud|Hud' >/dev/null 2>&1 && echo 'HUD window visible' || echo 'no HUD window found by name'); $(xdotool key Escape; sleep 1; echo closed)"
rm -f $O/unity-scope-applications.service
gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.ReloadConfig > /dev/null
stopscope
echo "  override removed; unity-scope-loader for applications restarted on demand"
journalctl --user -b --no-pager -o short-unix | grep -E "DashView|ScopeView|Unable to launch" | tail -10 | sed 's/^/  j: /'
