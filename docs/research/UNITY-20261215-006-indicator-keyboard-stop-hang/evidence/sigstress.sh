#!/bin/bash
# sigstress.sh TAG N - UNITY-20261215-006 on target (as mike over ssh, sudo for the capture only): N stops of
# indicator-keyboard.service (systemctl --user restart; systemd sends SIGTERM) while a background job switches
# the current input source back and forth with gsettings, so the service's main loop is busy when SIGTERM lands.
# Each stop is timed from systemd's "Stopping" to "Stopped"; a stop-sigterm longer than 3 s is captured
# passively: threads' wchan, kernel stacks and signal masks at 3 s; gcore and a gdb backtrace only if still
# stuck at 30 s (a synchronous D-Bus call ends at 25 s; the suspected deadlock lasts until SIGKILL at 90 s).
# SIGTERM comes 1-2 s after the service answers on its bus name (its startup, with synchronous proxy calls,
# is done); the background job switches every 0.1 s so the peers of those calls keep answering.
set -u
TAG=${1:?tag}; N=${2:?N}; O=/var/tmp/a-1215-006; mkdir -p $O
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
K=org.gnome.desktop.input-sources
cur0=$(gsettings get $K current)
echo "== $TAG $(date -u +%FT%TZ) indicator-keyboard $(dpkg-query -W -f '${Version}' indicator-keyboard); sources $(gsettings get $K sources); current $cur0"
( while :; do gsettings set $K current 0; sleep 0.1; gsettings set $K current 1; sleep 0.1; done ) & BUSY=$!
slow=0; hung=0; max=0
for i in $(seq 1 $N); do
  IK=$(systemctl --user show -p MainPID --value indicator-keyboard.service)
  r0=$SECONDS
  until timeout 2 gdbus introspect --session --dest com.canonical.indicator.keyboard --object-path /com/canonical/indicator/keyboard > /dev/null 2>&1 || [ $((SECONDS - r0)) -ge 60 ]; do sleep 0.5; done
  ready=$((SECONDS - r0)); sleep 1.$((RANDOM % 10))
  t0=$(date +%s%N)
  systemctl --user restart indicator-keyboard.service & R=$!
  since=""; caught=0
  while kill -0 $R 2>/dev/null; do
    st=$(systemctl --user show -p SubState --value indicator-keyboard.service)
    if [ "$st" = stop-sigterm ]; then
      [ -z "$since" ] && since=$(date +%s)
      if [ $(( $(date +%s) - since )) -ge 3 ] && [ $caught = 0 ]; then
        caught=1; hung=$((hung + 1))
        {
          echo "$TAG round $i: stop-sigterm for 3 s, pid $IK"
          for t in /proc/$IK/task/*; do
            echo "-- tid ${t##*/} $(cat $t/comm) state $(awk '{print $3}' $t/stat) wchan $(cat $t/wchan) $(grep -E '^SigBlk' $t/status)"
            sudo cat $t/stack 2>/dev/null | head -12
          done
          grep -E 'SigBlk|SigIgn|SigCgt' /proc/$IK/status
        } > $O/$TAG-$i.threads.txt 2>&1
      fi
      if [ $(( $(date +%s) - since )) -ge 30 ] && [ $caught = 1 ]; then
        caught=2
        sudo timeout 30 gcore -o $O/$TAG-$i.core $IK > $O/$TAG-$i.gcore.log 2>&1
        sudo timeout 30 gdb -q -batch -iex "set debuginfod enabled off" -p $IK -ex "info threads" -ex "thread apply all bt" > $O/$TAG-$i.bt.txt 2>&1
      fi
    fi
    sleep 0.2
  done
  ms=$(( ($(date +%s%N) - t0) / 1000000 ))
  [ $ms -gt $max ] && max=$ms
  [ $ms -gt 2000 ] && { slow=$((slow + 1)); echo "   round $i: ready after ${ready} s, restart took $ms ms (capture stage: $caught)"; }
done
kill $BUSY; wait $BUSY 2>/dev/null
gsettings set $K current "${cur0#uint32 }"
echo "RESULT $TAG: $N stops, slow (>2 s) $slow, stop-sigterm >3 s $hung, slowest restart $max ms; current restored to $(gsettings get $K current)"
journalctl --user -b --no-pager --since "-$((N * 4 + 120))s" -u indicator-keyboard.service | grep -cE "timed out|Killing"
