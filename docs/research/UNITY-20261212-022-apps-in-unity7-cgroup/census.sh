#!/bin/bash
# census.sh TAG - UNITY-20261212-022 on target2 (as mike over ssh), read-only facts: launch applications the way a user
# does (xdotool keys and clicks only), record for each launch path the new processes and their cgroup, then send
# compiz an ordinary SIGSEGV (as in UNITY-20261202-001) and record which of those processes survive the restart of
# unity7.service. Paths: launcher icon, dash search, Alt+F2 command, Ctrl+Alt+T, xdg-open typed in an app's terminal.
set -u
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
snap() { ps -u mike -o pid= | tr -d ' ' | sort -n; }
cg() { sed 's|^0::/user.slice/user-1000.slice/||' /proc/$1/cgroup 2>/dev/null; }
LIST=/tmp/census-$1.list; : > $LIST
step() { # $1 path name; rest: the action
  local name=$1; shift
  local before; before=$(snap)
  "$@"; sleep 8
  comm -13 <(echo "$before") <(snap) | while read -r p; do
    c=$(ps -o comm= -p "$p" 2>/dev/null) || continue
    case $c in ps|sort|comm|sed|tr|sleep|xdotool|bash|grep|pgrep) continue;; esac
    echo "$name $p $c $(cg $p)" | tee -a $LIST
  done
}
launcher() { xdotool mousemove 32 120 click 1; sleep 6; }
dash()     { xdotool key super; sleep 2; xdotool type --delay 80 xterm; sleep 2; xdotool key Return; }
altf2()    { xdotool key alt+F2; sleep 2; xdotool type --delay 60 'xterm -T altf2'; sleep 2; xdotool key Return; }
ctrlaltt() { xdotool key ctrl+alt+t; }
xdgopen()  { w=$(xdotool search --name '^altf2$' | head -1); [ -n "$w" ] && xdotool windowactivate --sync "$w" && xdotool type --delay 60 'xdg-open /usr/share/doc/xterm/README.Debian.gz &' && xdotool key Return; }
echo "== census $1 $(date -u +%FT%TZ) boot $(uptime -s): compiz $cp age $(ps -o etimes= -p $cp | tr -d ' ') s, unity7 $(systemctl --user show -p KillMode -p Restart -p NRestarts unity7.service | xargs)"
echo "-- launches (path pid comm cgroup)"
step launcher launcher
step dash dash
step altf2 altf2
step ctrl-alt-t ctrlaltt
step xdg-open xdgopen
echo "-- per cgroup: $(awk '{print $4}' $LIST | sort | uniq -c | tr '\n' ';')"
echo "-- kill -SEGV compiz $cp at $(date -u +%T)Z"
kill -SEGV "$cp"; sleep 20
echo "   unity7 $(systemctl --user show -p NRestarts -p ActiveState unity7.service | xargs); compiz now $(pgrep -u mike -x compiz | head -1)"
while read -r name p c g; do
  if kill -0 "$p" 2>/dev/null; then s=alive; else s=gone; fi
  echo "   $name $p $c $g: $s"
done < $LIST
echo "-- survivors by path: $(while read -r name p c g; do kill -0 "$p" 2>/dev/null && echo "$name"; done < $LIST | sort | uniq -c | tr '\n' ';') of $(wc -l < $LIST) processes"
journalctl --user -q --no-pager --since "-40s" | grep -E "unity7.service: (Main process exited|Scheduled restart|Killing process)" | sed 's/^/   journal: /' | head -20
