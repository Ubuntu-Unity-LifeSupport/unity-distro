#!/bin/bash
# reboots.sh - builder: real restarts of target from the login screen; how long did LightDM take to stop (from the journal of the boot before)
# part 1: automatic login, log out, 2, 5 or 10 s at the login screen, restart (10 times); part 2: no automatic login, restart 20 s after the login screen came (5 times)
T="ssh -o ConnectTimeout=5 -o ServerAliveInterval=5 -o ServerAliveCountMax=3 target"
CONF=/etc/lightdm/lightdm.conf.d/99-a-test.conf
up() { for i in $(seq 120); do b=$($T cat /proc/sys/kernel/random/boot_id 2>/dev/null); [ -n "$b" ] && [ "$b" != "$1" ] && { echo "$b"; return 0; }; sleep 2; done; return 1; }
stop_time() { $T "echo 2020 | sudo -S -p '' journalctl -b -1 -u lightdm --no-pager -o short-unix | grep -E 'Stopping|Stopped|timed out|Killing' | cut -c1-110" | python3 -c "
import sys
l=[x.split() for x in sys.stdin if x[:1].isdigit()]
k=max([i for i,x in enumerate(l) if 'Stopping' in ' '.join(x)] or [0]); l=l[k:]; s=[float(l[0][0])]
t=float(l[-1][0])-s[-1] if s else -1
print('$1: stop took %.1f s%s' % (t, '  HANGS' if any('timed' in ' '.join(x) for x in l) else ''))"; }
greeter() { for i in $(seq 60); do $T 'ps -C lightdm-gtk-gre -o pid=' > /dev/null && return 0; sleep 1; done; return 1; }
b=$($T cat /proc/sys/kernel/random/boot_id)
n=0
for w in 2 5 10 2 5 10 2 5 10 2; do
  test -e ~/coordinator/PAUSE && { echo PAUSE; exit 1; }
  n=$((n+1))
  for i in $(seq 60); do $T 'ps -C nm-applet -o pid=' > /dev/null && break; sleep 1; done; sleep 45
  $T 'bash ~/p4/s.sh gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1' > /dev/null 2>&1
  greeter || { echo "$n: no login screen"; exit 1; }
  sleep "$w"; $T "echo 2020 | sudo -S -p '' systemctl reboot" 2>/dev/null
  b=$(up "$b") || { echo "$n: not up again"; exit 1; }
  stop_time "after a log-out $n, $w s"
done
$T "echo 2020 | sudo -S -p '' sh -c 'printf \"[Seat:*]\nautologin-user=\n\" > $CONF'"
$T "echo 2020 | sudo -S -p '' systemctl reboot" 2>/dev/null; b=$(up "$b") || exit 1
for n in 1 2 3 4 5; do
  test -e ~/coordinator/PAUSE && { echo PAUSE; break; }
  greeter || { echo "$n: no login screen"; break; }
  sleep 20; echo "sessions of mike on the seat: $($T 'loginctl list-sessions --no-legend | grep -c "mike.*seat0"')"
  $T "echo 2020 | sudo -S -p '' systemctl reboot" 2>/dev/null
  b=$(up "$b") || { echo "$n: not up again"; exit 1; }
  stop_time "from the login screen after a boot $n"
done
$T "echo 2020 | sudo -S -p '' rm -f $CONF; echo 2020 | sudo -S -p '' systemctl reboot" 2>/dev/null; b=$(up "$b"); $T "ls /etc/lightdm/lightdm.conf.d"
date -u +%T
