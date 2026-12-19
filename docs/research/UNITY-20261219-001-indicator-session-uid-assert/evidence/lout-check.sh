#!/bin/bash
# UNITY-20261219-001: after a logout and a new login in the same boot, report what followed the EVENT marker:
# indicator-session-service assertion or abort, the stop of the indicator's user unit and of accounts-daemon, crash files.
TAG=$1
echo "== $TAG boot $(cut -c1-8 /proc/sys/kernel/random/boot_id) indicator-session $(dpkg-query -W -f '${Version}' indicator-session)"
SINCE=$(journalctl -b --no-pager -o short-iso-precise -t a-1219 | grep "EVENT $TAG logout start" | tail -1 | awk '{print $1}')
echo "marker: $SINCE"
J="journalctl -b --no-pager -o short-precise --since $SINCE"
echo "assert/abort lines: $($J | grep -cE 'indicator-session.*(assert|ERROR:|core-dump|dumped core|SIGABRT)|users.c:58')"
$J | grep -E 'indicator-session.*(assert|ERROR:|dumped|SIGABRT)|users.c:58' | head -3 | cut -c1-200
$J | grep -E 'Stopping accounts-daemon|Stopped accounts-daemon|Stopping indicator-session|Stopped indicator-session|indicator-session.service: (Main process|Failed|Deactivated)|Started indicator-session' | head -6 | cut -c1-170
echo "crash files: $(ls -1 /var/crash 2>/dev/null | grep -c indicator-session) indicator-session, newest: $(ls -t /var/crash 2>/dev/null | head -1)"
echo "sessions: $(loginctl list-sessions --no-legend | awk '{print $1":"$3":"$5}' | tr '\n' ' ')"
