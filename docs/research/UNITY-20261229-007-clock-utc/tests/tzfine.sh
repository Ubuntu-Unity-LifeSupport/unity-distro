#!/bin/bash
# tzfine.sh FROM TO STEP (milliseconds) - target, AS ROOT: restart the clock, with
# the end of systemd-timedated (its main process, SIGTERM) at a finer grain
export LC_ALL=C
u() { runuser -u mike -- env XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus "$@"; }
label() {
  u gdbus call --session --dest com.canonical.indicator.datetime --object-path /com/canonical/indicator/datetime \
    --method org.gtk.Actions.Describe desktop-header 2>&1 | grep -o "'label': <'[^']*'>" | sed "s/.*<'//;s/'>//"
}
bad=0; n=0; skipped=0
u systemctl --user daemon-reload
for ((ms = $1; ms <= $2; ms += $3)); do
  timedatectl show -p Timezone > /dev/null
  p=$(systemctl show -p MainPID --value systemd-timedated.service)
  u systemctl --user restart --no-block indicator-datetime.service
  sleep "0.$(printf %03d "$ms")"; [ "$p" -gt 0 ] && kill -TERM "$p" || skipped=$((skipped + 1))
  sleep 2.5; l=$(label); h=$(date +%H:%M); n=$((n + 1))
  [ "${l%:*}" = "${h%:*}" ] || { bad=$((bad + 1)); echo "WRONG at $ms ms: label $l, local $h"; }
done
echo "$n restarts, $bad wrong, timedated was not running in $skipped"
