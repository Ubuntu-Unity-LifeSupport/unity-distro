#!/bin/bash
# check.sh TAG - UNITY-20261220-007 on target2 (as mike over ssh), after the password: watch 40 s for a greeter coming
# back, then list the lock-relevant calls of the run from both bus recordings.
set -u
TAG=${1:?tag}
S=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0" && $6=="user" {print $1}')
for i in $(seq 1 40); do
  echo "$(date -u +%T)Z VT $(cat /sys/class/tty/tty0/active) Active $(loginctl show-session $S -p Active --value) LockedHint $(loginctl show-session $S -p LockedHint --value) greeter $(loginctl list-sessions --no-legend | awk '$6=="greeter"{print $1}')"
  sleep 1
done | uniq -f1
blk() { awk '/^‣/{if(b!="")print b; b=$0; next} {b=b" | "$0} END{print b}' "$1"; }
echo "--- system bus: lock calls"
blk /tmp/q-$TAG-sys.txt | grep -E "Type=method_call" | grep -E "Destination=org.freedesktop.DisplayManager|Member=(LockSession|UnlockSession|SetLockedHint|ActivateSession)" | grep -vE "Interface=org.freedesktop.DBus.Properties" | grep -oE 'Timestamp="[^"]*"|Sender=[^ ]+|Path=[^ ]+|Member=[A-Za-z]+' | paste - - - - | sed 's/Timestamp="[A-Za-z]* [0-9-]* //; s/ UTC"//'
echo "--- session bus: Lock / SetActive / logout / end-session calls"
blk /tmp/q-$TAG-user.txt | grep -E "Type=method_call|Type=signal" | grep -E "Member=(Lock|SetActive|Logout|RequestLogout|Shutdown|ActiveChanged|Open|Close|Canceled|ConfirmedLogout|QueryEndSession|EndSession|CancelEndSession)\b" | grep -oE 'Timestamp="[^"]*"|Type=[a-z_]+|Sender=[^ ]+|Destination=[^ ]+|Interface=[^ ]+|Member=[A-Za-z]+' | paste - - - - - - | sed 's/Timestamp="[A-Za-z]* [0-9-]* //; s/ UTC"//' | cut -c1-200
echo "--- who: $(for n in $(blk /tmp/q-$TAG-user.txt | grep -E 'Member=(Lock|SetActive)\b' | grep -oE 'Sender=:1\.[0-9]+' | sort -u | cut -d= -f2); do p=$(busctl --user status $n 2>/dev/null | awk -F= '/^PID=/{print $2}'); echo -n "$n=$p($(cat /proc/$p/comm 2>/dev/null)) "; done)"
