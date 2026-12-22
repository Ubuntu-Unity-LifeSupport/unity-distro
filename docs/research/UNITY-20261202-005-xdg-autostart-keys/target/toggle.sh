#!/bin/bash
# toggle.sh - UNITY-20261202-005/-004 on target as mike: switch each condition key on and off during the session and
# record whether the entry's program starts and stops (cinnamon-session follows the key).
set -u
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
S=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0" && $6=="user" {print $1}')
state() { echo "VT $(cat /sys/class/tty/tty0/active) $(loginctl show-session $S -p Active -p LockedHint | tr '\n' ' ')"; }
procs() { local prog=$1 out="" p
  for p in $(pgrep -u mike -f -- "[${prog:0:1}]${prog:1}"); do
    grep -q -- "$prog" /proc/$p/cmdline 2>/dev/null || continue
    out="$out $p($(sed 's#.*/##' /proc/$p/cgroup 2>/dev/null))"
  done
  echo "${out:- not running}"; }
echo "== toggle $(date -u +%FT%T)Z $(state)"
run() { local schema=$1 key=$2 prog=$3 orig v
  orig=$(gsettings get $schema $key)
  echo "$schema $key initially $orig ->$(procs $prog)"
  for v in true false true; do
    gsettings set $schema $key $v; sleep 8
    echo "  set $v ->$(procs $prog)"
  done
  gsettings set $schema $key $orig; sleep 8
  echo "  restored $orig ->$(procs $prog)"
}
run org.gnome.desktop.a11y.applications screen-keyboard-enabled onboard
run org.gnome.desktop.a11y always-show-universal-access-status a11y-profile-manager-indicator
run org.nemo.desktop show-desktop-icons nemo-desktop
echo "== end $(date -u +%FT%T)Z $(state)"
