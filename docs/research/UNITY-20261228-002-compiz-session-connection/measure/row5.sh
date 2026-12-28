#!/bin/bash
# row5.sh OUT - test machine, as mike over ssh, nobody logged in on the seat, login screen with t005b chosen, p4keyd running.
# Row 5 of UNITY-20261228-002: five ordinary logouts and one restart of the shell by a plain signal, on compiz +unity5. Reads crash files, touches none.
S() { echo 2020 | sudo -S -p "" "$@"; }
cd /home/mike/p4 || exit 1
export LC_ALL=C
O=$1; test -e "$O" && { echo "$O exists, take a new name"; exit 1; }
T() { date -u +%T; }
say() { echo "$(T) $*" | tee -a "$O"; }
sess() { loginctl list-sessions --no-legend | awk '$3=="t005b" && $4=="seat0"{print $1}' | tail -1; }
U=$(id -u t005b)
as() { S -u t005b env DISPLAY=:0 XAUTHORITY=/home/t005b/.Xauthority HOME=/home/t005b XDG_RUNTIME_DIR=/run/user/$U DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$U/bus "$@"; }
crashes() { S ls -l --time-style=full-iso /var/crash | awk 'NR>1{print $5,$6,$7,$9}'; }
login() {
  local i
  python3 kb.py key type:2020 enter
  for i in $(seq 1 100); do [ -n "$(sess)" ] && break; sleep 0.3; done
  [ -n "$(sess)" ] || { say "NO SESSION, row stopped"; exit 1; }
  for i in $(seq 1 60); do pgrep -u t005b -x compiz >/dev/null && break; sleep 0.5; done
  sleep 12
}
state() { # compiz of the session, its version on disk, whether it runs files that are gone, whether the shell answers
  local p; p=$(pgrep -u t005b -x compiz | tr '\n' ' ')
  say "$1: compiz pid ${p:-NONE}; deleted files mapped: $(S grep -c '(deleted)' /proc/${p%% *}/maps 2>/dev/null); shell on the bus: $(as busctl --user status com.canonical.Unity >/dev/null 2>&1 && echo yes || echo NO)"
}

say "start; $(dpkg-query -W -f '${Package} ${Version}  ' compiz compiz-core compiz-gnome compiz-plugins-default libcompizconfig0 libdecoration0t64)"
say "clock synchronized: $(timedatectl show -p NTPSynchronized --value)"
crashes > stop/row5-crash-before.txt
t0=$(date '+%F %T')
for n in 1 2 3 4 5; do
  login; state "login $n"
  p=$(pgrep -u t005b -x compiz | head -1)
  as gnome-session-quit --logout --no-prompt >/dev/null 2>&1
  for i in $(seq 1 120); do [ -d "/proc/$p" ] || break; sleep 0.25; done
  [ -d "/proc/$p" ] && say "logout $n: compiz $p STILL THERE after 30 s" || say "logout $n: compiz $p gone"
  for i in $(seq 1 80); do [ -z "$(sess)" ] && pgrep -u lightdm -f greeter >/dev/null && break; sleep 0.25; done
  say "logout $n: session $([ -z "$(sess)" ] && echo ended || echo STILL THERE)"
  sleep 8
done
login; state "login 6, before the signal"
p=$(pgrep -u t005b -x compiz | head -1); s=$(sess)
S kill -TERM "$p"; say "SIGTERM to compiz $p"
for i in $(seq 1 120); do q=$(pgrep -u t005b -x compiz | head -1); [ -n "$q" ] && [ "$q" != "$p" ] && break; sleep 0.25; done
sleep 10; state "after the signal"
say "session before $s, now $(sess)"
as gnome-session-quit --logout --no-prompt >/dev/null 2>&1; sleep 15
say "last logout: session $([ -z "$(sess)" ] && echo ended || echo STILL THERE)"
crashes > stop/row5-crash-after.txt
if cmp -s stop/row5-crash-before.txt stop/row5-crash-after.txt; then say "crash files: none new, none changed"; else say "CRASH FILES DIFFER:"; diff stop/row5-crash-before.txt stop/row5-crash-after.txt | tee -a "$O"; fi
say "journal, compiz ended by a signal or an abort since the start: $(S journalctl -q --since "$t0" | grep -ciE 'compiz.*(segfault|dumped core|SIGSEGV|SIGABRT)|(status=11|signal=SEGV|signal=ABRT).*(unity|compiz)')"
say "end"
