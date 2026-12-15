#!/bin/bash
# census2.sh TAG - UNITY-20261212-022 on target2 (as mike over ssh), read-only facts, second set of launch paths:
# mate-calc from the dash; an app opened from another app (gio open typed into a dash-launched xterm, the way an
# application opens a file with its default handler); Files (nemo) from the dash, where the window may belong to the
# already running nemo-desktop. Records the cgroup of each new process (and of the process owning the new window),
# then sends compiz an ordinary SIGSEGV and records which survive.
set -u
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
snap() { ps -u mike -o pid= | tr -d ' ' | sort -n; }
cg() { sed 's|^0::/user.slice/user-1000.slice/||' /proc/$1/cgroup 2>/dev/null; }
LIST=/tmp/census2-$1.list; : > $LIST
step() {
  local name=$1; shift
  local before; before=$(snap)
  "$@"; sleep 10
  comm -13 <(echo "$before") <(snap) | while read -r p; do
    c=$(ps -o comm= -p "$p" 2>/dev/null) || continue
    case $c in ps|sort|comm|sed|tr|sleep|xdotool|bash|grep|pgrep|bwrap|glycin-image-rs|glycin-svg) continue;; esac
    echo "$name $p $c $(cg $p)" | tee -a $LIST
  done
  w=$(xdotool getactivewindow 2>/dev/null); wp=$( [ -n "$w" ] && xdotool getwindowpid "$w" 2>/dev/null)
  echo "   $name: active window $w '$(xdotool getwindowname "$w" 2>/dev/null)' pid ${wp:-?} $( [ -n "$wp" ] && echo "$(ps -o comm= -p $wp) $(cg $wp)")"
  [ -n "$wp" ] && ! grep -q " $wp " $LIST && echo "$name-window $wp $(ps -o comm= -p $wp) $(cg $wp)" >> $LIST
}
dashrun() { xdotool key super; sleep 2; xdotool type --delay 80 "$1"; sleep 3; xdotool key Return; }
calc()  { dashrun mate-calc; }
term()  { dashrun xterm; }
gioopen() { w=$(xdotool search --class xterm | tail -1); xdotool windowactivate --sync "$w"; xdotool type --delay 60 'gio open /etc/os-release'; xdotool key Return; sleep 6; }
files() { dashrun nemo; }
echo "== census2 $1 $(date -u +%FT%TZ) boot $(uptime -s): compiz $cp age $(ps -o etimes= -p $cp | tr -d ' ') s, unity7 $(systemctl --user show -p NRestarts unity7.service | xargs)"
step dash-calc calc
step dash-xterm term
step gio-open-from-xterm gioopen
step dash-files files
echo "-- per cgroup: $(awk '{print $4}' $LIST | sort | uniq -c | tr '\n' ';')"
echo "-- kill -SEGV compiz $cp at $(date -u +%T)Z"
kill -SEGV "$cp"; sleep 20
echo "   unity7 $(systemctl --user show -p NRestarts -p ActiveState unity7.service | xargs); compiz now $(pgrep -u mike -x compiz | head -1)"
while read -r name p c g; do
  if kill -0 "$p" 2>/dev/null; then s=alive; else s=gone; fi
  echo "   $name $p $c $g: $s"
done < $LIST
