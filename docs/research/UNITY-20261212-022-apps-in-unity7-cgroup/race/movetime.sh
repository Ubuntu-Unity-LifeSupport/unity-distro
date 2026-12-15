#!/bin/bash
# movetime.sh N - UNITY-20261212-022 on target2 (as mike over ssh, in the user's session bus): how long a scope move takes.
# For N runs: start a sleeping process, call org.freedesktop.systemd1.Manager.StartTransientUnit for an
# app-test-<pid>.scope with PIDs=[pid] (what gnome_start_systemd_scope sends), and time from just before the call until
# /proc/PID/cgroup shows the new scope. busctl's own start-up is included, so this is an upper bound for an
# in-process async call on an existing connection. The scope ends with its sleep.
set -u
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus XDG_RUNTIME_DIR=/run/user/1000
for i in $(seq "$1"); do
  sleep 30 & p=$!
  t1=$(date +%s%N)
  busctl --user call org.freedesktop.systemd1 /org/freedesktop/systemd1 org.freedesktop.systemd1.Manager \
    StartTransientUnit 'ssa(sv)a(sa(sv))' "app-test-$p.scope" fail 2 PIDs au 1 "$p" CollectMode s inactive-or-failed 0 > /dev/null
  t2=$(date +%s%N)
  until grep -q "app-test-$p.scope" /proc/$p/cgroup; do :; done
  t3=$(date +%s%N)
  echo "run $i pid $p: call returned $(( (t2 - t1) / 1000 )) us, cgroup changed $(( (t3 - t1) / 1000 )) us after the call"
  kill $p
done
