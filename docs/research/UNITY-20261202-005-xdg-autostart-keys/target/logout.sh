#!/bin/bash
# logout.sh - UNITY-20261202-005/-004 on target as mike: with onboard (screen keyboard on), nemo-desktop and
# update-notifier running under cinnamon-session, log out without a dialog and time until the session is gone;
# then list what is left of the programs.
set -u
OUT=$HOME/ascap/logout.txt
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
S=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0" && $6=="user" {print $1}')
gsettings set org.gnome.desktop.a11y.applications screen-keyboard-enabled true; sleep 8
pids=""
for prog in onboard nemo-desktop update-notifier; do
  for p in $(pgrep -u mike -f -- "[${prog:0:1}]${prog:1}"); do
    grep -q -- "$prog" /proc/$p/cmdline 2>/dev/null && pids="$pids $p:$prog:$(sed 's#.*/##' /proc/$p/cgroup)"
  done
done
{
echo "== logout $(date -u +%FT%T)Z session $S"
echo "running:$pids"
echo "XSMP clients: $(gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.GetClients 2>/dev/null | grep -o 'Client[0-9]*' | wc -l)"
} > $OUT
# the screen keyboard back off for the next login (gsettings persists)
gsettings set org.gnome.desktop.a11y.applications screen-keyboard-enabled false
t0=$(date +%s.%N)
gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.Logout 1 >/dev/null 2>&1 &
for i in $(seq 1 1200); do
  st=$(loginctl show-session $S -p State --value 2>/dev/null)
  [ -z "$st" ] || [ "$st" = closing ] && break
  sleep 0.1
done
t1=$(date +%s.%N)
echo "session $S state '${st:-gone}' after $(echo "$t1 - $t0" | bc)s" >> $OUT
for i in $(seq 1 1200); do
  [ -z "$(loginctl show-session $S -p State --value 2>/dev/null)" ] && break
  sleep 0.1
done
echo "session $S gone after $(echo "$(date +%s.%N) - $t0" | bc)s" >> $OUT
left=""
for x in $pids; do p=${x%%:*}; [ -d /proc/$p ] && left="$left $x"; done
echo "left of those programs:${left:- none}" >> $OUT
echo "user processes outside the user manager and ssh: $(ps -u mike -o pid=,cgroup= | grep -vE 'user@|session-[0-9]+\.scope.*sshd|/session-1[0-9]\.scope' | wc -l)" >> $OUT
