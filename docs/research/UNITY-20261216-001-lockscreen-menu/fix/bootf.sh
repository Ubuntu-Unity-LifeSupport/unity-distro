#!/bin/bash
# bootf.sh TAG - UNITY-20261216-001 cell F on target2 (as mike over ssh), once per cold boot: waits until the Unity
# session is 70 s old, then runs observe.sh TAG A 1 5 (one -003-order run: trip to the greeter, unlock-session +
# chvt 7, lock, 5 s, click the session indicator). Then prints the greeter state of this boot from lightdm.log (whose
# [+s] times count from lightdm's start): how many X servers and greeter sessions lightdm created before and during the
# run (the trip's greeter is the first greeter X server of the boot when only one X server, :0, existed before), and
# the VT and active-session changes with their times; plus the unity binaries' versions.
set -u
TAG=${1:?tag}
export LC_ALL=C
until c=$(pgrep -u mike -x compiz | head -1) && [ -n "$c" ] && [ "$(ps -o etimes= -p $c | tr -d ' ')" -ge 70 ]; do sleep 5; done
echo "== bootf $TAG $(date -u +%FT%TZ) boot $(uptime -s) (local), NTPSynchronized $(timedatectl show -p NTPSynchronized --value)"
dpkg-query -W unity libunity-core-6.0-9 unity-services unity-schemas unity-uwidgets | sed 's/^/  /'
cur() { sudo awk '/Starting Light Display Manager/{n=0; delete a} {a[++n]=$0} END{for(i=1;i<=n;i++) print a[i]}' /var/log/lightdm/lightdm.log; }  # this lightdm instance only
L=$(cur)
echo "  before the run: X servers $(grep -c 'Creating display server of type x' <<<"$L"), greeter sessions $(grep -c 'Creating greeter session' <<<"$L")"
bash /home/mike/p1/observe.sh "$TAG" A 1 5
cur > /home/mike/p1/$TAG-lightdm.log
echo "  after the run: X servers $(grep -c 'Creating display server of type x' /home/mike/p1/$TAG-lightdm.log), greeter sessions $(grep -c 'Creating greeter session' /home/mike/p1/$TAG-lightdm.log)"
grep -nE 'Creating (greeter session|display server)|Starting local X display|Using VT|Activating VT|changes active session|switching to existing|Switching to greeter|Display server ready|Stopping greeter|Locking login1|Activating login1|Unlocking' /home/mike/p1/$TAG-lightdm.log | sed 's/^/  /'
cat /home/mike/p1/$TAG-cell.txt
