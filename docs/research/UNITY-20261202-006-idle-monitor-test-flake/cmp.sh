#!/bin/sh
# cmp.sh: 100 runs (4 workers x 25) of each tree; s18 = unchanged test, s18p = prototype
sed -i 's#/s18/#/s18p/#g' /s18p/gnome-settings-daemon/Makefile
cd /s18p/gnome-settings-daemon && rm -f test-idle-monitor-dbus test_idle_monitor_dbus-test-idle-monitor-dbus.o && make test-idle-monitor-dbus >/cmp-build.log 2>&1 || { echo build failed; exit 1; }
for t in s18 s18p; do for w in 1 2 3 4; do ( cd /$t/gnome-settings-daemon
 for i in $(seq 25); do r=$(GSETTINGS_BACKEND=memory G_DEBUG=gc-friendly timeout -k 5 120 xvfb-run -a ./test-idle-monitor-dbus 2>&1); rc=$?
 echo "$t rc=$rc checks=$(echo "$r" | grep -cE '^(ok|not ok)') fails=[$(echo "$r" | sed -n 's/^not ok [0-9]* //p' | tr '\n' ',')]"; done ) & sleep 1; done; wait; done
