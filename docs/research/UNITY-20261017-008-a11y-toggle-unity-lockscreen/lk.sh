#!/bin/bash
# lk.sh NAME [SECONDS] -- TRIGGER... : UNITY-20261017-008 recorder (copy of UNITY-20261017-005 lk.sh) on target-desktop (as mike over ssh), the format of
# UNITY-20261008-006's runs. Records into ~/s008/NAME/: session.log (dbus-monitor, ScreenSaver interfaces and Unity's
# session signals), system.log (login1 Session lock calls/signals, as root), state.txt (VT, LockedHint, Active,
# IdleHint, Unity's lock state, org.gnome.ScreenSaver GetActive and owner, DPMS) before and at t+2/5/12 (or every
# SECONDS/4 up to SECONDS), journal.txt (journal of the run). TRIGGER runs as a shell command line in the session env.
set -u
name=$1; shift; dur=12
if [ "${1:-}" != "--" ]; then dur=$1; shift; fi
shift
trig="$*"
d=~/s008/$name; mkdir -p $d
sp=$(pgrep -x compiz | head -1)
mapfile -t envs < <(tr '\0' '\n' < /proc/$sp/environ)
export $(printf '%s\n' "${envs[@]}" | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS)=')
sid=$(loginctl list-sessions --no-legend | awk '$3 == "mike" && $4 == "seat0" {print $1}' | head -1)
state() {
  echo "== $(date +%T.%3N) $1" >> $d/state.txt
  echo "VT $(sudo fgconsole) LockedHint $(loginctl show-session $sid -p LockedHint --value) Active $(loginctl show-session $sid -p Active --value) IdleHint $(loginctl show-session $sid -p IdleHint --value) unity-locked $(timeout 3 gdbus call --session -d com.canonical.Unity -o /com/canonical/Unity/Session -m com.canonical.Unity.Session.IsLocked 2>/dev/null || echo n/a)" >> $d/state.txt
  echo "gnome.GetActive $(timeout 3 gdbus call --session -d org.gnome.ScreenSaver -o /org/gnome/ScreenSaver -m org.gnome.ScreenSaver.GetActive 2>&1 | head -1)" >> $d/state.txt
  echo "gnome.ScreenSaver owner $(timeout 3 gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetConnectionUnixProcessID org.gnome.ScreenSaver 2>&1 | head -1) light-locker $(pgrep -x light-locker | xargs)" >> $d/state.txt
  xset q 2>/dev/null | grep -E "timeout:|Monitor is" >> $d/state.txt
}
t0=$(date '+%F %T')
dbus-monitor --session "interface='org.gnome.ScreenSaver'" "interface='org.freedesktop.ScreenSaver'" "interface='com.canonical.Unity.Session'" > $d/session.log 2>&1 & m1=$!
sudo dbus-monitor --system "interface='org.freedesktop.login1.Session'" "interface='org.freedesktop.login1.Manager',member='LockSession'" "interface='org.freedesktop.login1.Manager',member='UnlockSession'" "interface='org.freedesktop.login1.Manager',member='PrepareForSleep'" > $d/system.log 2>&1 & m2=$!
sleep 1; state before
echo "== $(date +%T) trigger: $trig" >> $d/state.txt
env -i "${envs[@]}" bash -c "$trig" >> $d/trigger.out 2>&1 &
if [ $dur = 12 ]; then marks="2 5 12"; else s=$((dur / 4)); marks="$s $((2 * s)) $((3 * s)) $dur"; fi
prev=0; for m in $marks; do sleep $((m - prev)); prev=$m; state "t+$m"; done
sudo kill $m2 2> /dev/null; kill $m1 2> /dev/null
journalctl --since "$t0" -o short-precise --no-pager > $d/journal.txt 2>&1
tail -n +1 $d/state.txt | grep -E "^==|^VT" | tail -6
