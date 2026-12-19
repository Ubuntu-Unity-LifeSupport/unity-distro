#!/bin/bash
# UNITY-20261219-001: after a boot, report on the PREVIOUS boot's shutdown: indicator-session-service assertion or
# abort, the stop order of accounts-daemon and the indicator's user unit, and new crash files. usage: poff-check.sh TAG
TAG=$1
echo "== $TAG boot $(cat /proc/sys/kernel/random/boot_id | cut -c1-8) prev $(journalctl --list-boots --no-pager | tail -2 | head -1 | awk '{print $2}' | cut -c1-8) indicator-session $(dpkg-query -W -f '${Version}' indicator-session)"
J="journalctl -b -1 --no-pager -o short-precise"
echo "assert/abort lines: $($J | grep -cE 'indicator-session.*(assert|ERROR:|core-dump|dumped core|SIGABRT)|users.c:58')"
$J | grep -E 'indicator-session.*(assert|ERROR:|dumped|SIGABRT)|users.c:58' | head -3 | cut -c1-200
$J | grep -E 'Stopping accounts-daemon|Stopped accounts-daemon|accounts-daemon.service: Deactivated|Stopping indicator-session|Stopped indicator-session|indicator-session.service: (Main process|Failed|Deactivated)|Reached target .*(shutdown|poweroff|final)' | head -8 | cut -c1-170
echo "crash files: $(ls -1 /var/crash 2>/dev/null | grep -c indicator-session) indicator-session, newest: $(ls -t /var/crash 2>/dev/null | head -1)"
