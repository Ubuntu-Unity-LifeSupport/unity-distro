#!/bin/bash
# segv2.sh - RECONSTRUCTION (the commands actually run are in fix/segv2-as-run.txt; they also printed ActiveState and
# Result, which this version leaves out). UNITY-20261214-001, second part of DC test 4 / C's check, on target2 (as mike over ssh) in a normal session
# at least 60 s old: the Python autostart units onboard and a11y-profile-manager-indicator. As run for logs/11 (second
# part), in three steps:
#   1. kill -SEGV of the main process, then 8 s later NRestarts, state and the unit's processes;
#   2. `systemctl --user kill -s SEGV --kill-whom=all`, then the same (systemd restarts the unit only once its last
#      process has ended, which can take longer than these 8 s);
#   3. SIGABRT to all processes (and SIGKILL if that left NRestarts unchanged), then the same.
# The raw journal lines (exits, "Scheduled restart") are in logs/11b-autostart-crash-journal.txt, taken with
#   journalctl --user -b -o short-monotonic | grep -E "app-(onboard|a11y).*(Main process exited|Scheduled restart|...)"
set -u
export XDG_RUNTIME_DIR=/run/user/1000
P=/sys/fs/cgroup/user.slice/user-1000.slice/user@1000.service/app.slice
procs() { cat "$P/$1/cgroup.procs" 2>/dev/null | tr '\n' ' '; }
nr() { systemctl --user show -p NRestarts --value "$1"; }
until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 60 ]; do sleep 5; done
echo "== segv autostart 2 $(date -u +%FT%TZ) boot $(uptime -s); unity-session $(dpkg-query -W -f='${Version}' unity-session)"
for s in 'app-onboard\x2dautostart@autostart.service' 'app-a11y\x2dprofile\x2dmanager\x2dindicator\x2dautostart@autostart.service'; do
  n0=$(nr "$s"); m0=$(systemctl --user show -p MainPID --value "$s"); b=$(procs "$s")
  kill -SEGV "$m0"; sleep 8
  echo "   $s: main pid $m0 SEGV -> NRestarts $n0 -> $(nr "$s"), processes before: $b now: $(procs "$s")"
  n1=$(nr "$s"); systemctl --user kill -s SEGV --kill-whom=all "$s"; sleep 8
  echo "   $s: SEGV to all processes -> NRestarts $n1 -> $(nr "$s"), processes now $(procs "$s")"
done
for s in 'app-onboard\x2dautostart@autostart.service' 'app-a11y\x2dprofile\x2dmanager\x2dindicator\x2dautostart@autostart.service'; do
  for sig in ABRT KILL; do
    n0=$(nr "$s"); systemctl --user kill -s $sig --kill-whom=all "$s"; sleep 8
    echo "   $s: SIG$sig to all processes -> NRestarts $n0 -> $(nr "$s"), processes now $(procs "$s")"
    [ "$(nr "$s")" != "$n0" ] && break
  done
done
