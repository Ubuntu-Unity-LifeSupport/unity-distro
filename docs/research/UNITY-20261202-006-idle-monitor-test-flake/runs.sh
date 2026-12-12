#!/bin/sh
# Start without a controlling terminal (setsid, stdin /dev/null): timeout runs its child in a background process
# group, so xvfb-run is stopped (state T) as soon as it touches the terminal.
# runs.sh N - UNITY-20261202-006: run test-idle-monitor-dbus N times per tree (+unity17 /s17, +unity18 /s18), first
# with 4 CPU burners (load), then without, under xvfb-run like debian/rules (GSETTINGS_BACKEND=memory,
# G_DEBUG=gc-friendly as AM_TESTS_ENVIRONMENT). One line per run: tree, mode, exit code (124 = hung, killed after
# 120 s), number of checks printed, failing test paths, load; the full output of every failed run goes to /runs-fail-<tree>-<mode>-<i>.txt.
N=${1:-20}
out=/runs-result.txt
: > $out
rm -f /runs-fail-*.txt
run_set() {
  mode=$1
  for i in $(seq $N); do
    for t in s17 s18; do
      cd /$t/gnome-settings-daemon
      res=$(GSETTINGS_BACKEND=memory G_DEBUG=gc-friendly timeout -k 10 120 xvfb-run -a ./test-idle-monitor-dbus 2>&1)
      rc=$?
      n=$(echo "$res" | grep -cE '^(ok|not ok)')
      fails=$(echo "$res" | grep -E "^not ok" | sed 's/^not ok [0-9]* //' | tr '\n' ',')
      echo "$t $mode run $i rc=$rc checks=$n fails=[$fails] last=[$(echo "$res" | grep -E '^(ok|not ok)' | tail -1 | cut -c1-60)] load=$(cut -d' ' -f1 /proc/loadavg)" >> $out
      [ $rc -ne 0 ] && echo "$res" > /runs-fail-$t-$mode-$i.txt
      [ $n -eq 0 ] && { echo "ABORT: no check ran" >> $out; kill $pids 2>/dev/null; exit 1; }
    done
  done
}
pids=
for k in 1 2 3 4; do sh -c 'while :; do :; done' & pids="$pids $!"; done
run_set load
kill $pids
run_set idle
echo done >> $out
