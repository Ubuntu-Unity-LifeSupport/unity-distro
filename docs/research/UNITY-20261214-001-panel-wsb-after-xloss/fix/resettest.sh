#!/bin/bash
# resettest.sh prepare|check - UNITY-20261214-001 DC tests 7 and 8, on target2 (as mike over ssh, sudo).
# Dummy user units with PartOf=graphical-session.target, Restart=on-failure, RestartSec=1s, StartLimitBurst=4 in 600 s,
# whose program fails (exit 2) until a flag file exists - the way bamfdaemon failed until the next X server was up.
#   prepare  t001-inactive and t001-ctrl1: started without the flag (3 failed starts), the flag is created before the
#            4th, which succeeds; then stopped: inactive with a full start-limit counter (bamf in L6CB5).
#            t001-failed and t001-ctrl2: the flag never exists; after 4 failed starts the unit is failed with a full
#            counter.
#            Controls: one more start of t001-ctrl1 and t001-ctrl2 must be refused (start-limit-hit), showing that
#            the dummies' state really blocks a start.
#            t001-missing: a not-found unit kept in memory (test 8).
#            Then the next session starts with `systemctl restart lightdm`.
#   check    after the next session is up: whether it started; whether t001-inactive and t001-failed can start now,
#            because run-systemd-session reset their counters; then removes the dummies.
set -u
export XDG_RUNTIME_DIR=/run/user/1000
U=~/.config/systemd/user
st() { systemctl --user show -p LoadState -p ActiveState -p Result -p NRestarts "$1" | tr '\n' ' '; }
case $1 in
prepare)
  mkdir -p $U; rm -f /tmp/t001-flag-*
  for n in inactive ctrl1 failed ctrl2; do
    printf '[Unit]\nDescription=UNITY-20261214-001 test dummy %s\nPartOf=graphical-session.target\nStartLimitIntervalSec=600\nStartLimitBurst=4\n[Service]\nExecStart=/bin/sh -c "test -e /tmp/t001-flag-%s && exec sleep 600; exit 2"\nRestart=on-failure\nRestartSec=1s\n' $n $n > $U/t001-$n.service
  done
  systemctl --user daemon-reload
  for n in inactive ctrl1 failed ctrl2; do systemctl --user start t001-$n.service 2>/dev/null; done
  sleep 2.5; touch /tmp/t001-flag-inactive /tmp/t001-flag-ctrl1; sleep 4
  for n in inactive ctrl1; do echo "   after the flag: t001-$n $(st t001-$n.service)"; systemctl --user stop t001-$n.service; done
  for n in ctrl1 ctrl2; do out=$(systemctl --user start t001-$n.service 2>&1); echo "   control t001-$n: start rc=$? -> $(st t001-$n.service) $out"; done
  systemctl --user start t001-missing.service 2>/dev/null
  for n in inactive failed missing; do echo "   before the next session: t001-$n $(st t001-$n.service)"; done
  echo "   restart lightdm at uptime $(cut -d' ' -f1 /proc/uptime)"
  sudo systemctl restart lightdm
  ;;
check)
  until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 30 ]; do sleep 5; done
  echo "   next session up: compiz $p age $(ps -o etimes= -p $p | tr -d ' ') s, unity7 $(systemctl --user show -p ActiveState --value unity7.service)"
  for n in inactive failed missing; do echo "   after session start: t001-$n $(st t001-$n.service)"; done
  touch /tmp/t001-flag-failed
  for n in inactive failed; do out=$(systemctl --user start t001-$n.service 2>&1); rc=$?; sleep 1.5; echo "   start t001-$n: rc=$rc -> $(st t001-$n.service) $out"; done
  for n in inactive ctrl1 failed ctrl2; do systemctl --user stop t001-$n.service 2>/dev/null; rm -f $U/t001-$n.service; done
  systemctl --user daemon-reload; systemctl --user reset-failed 't001-*' 2>/dev/null; rm -f /tmp/t001-flag-*; true
  ;;
esac
