#!/bin/bash
# rest14.sh - target, +unity8: packages against their files, the menu changed with the window open, which programs the three foreign icons start, search
export XDG_RUNTIME_DIR=/run/user/1000
D=$(dirname "$0")
S() { echo 2020 | sudo -S -p "" "$@"; }
date -u '+%F %TZ'
dpkg-query -W unity-control-center libunity-control-center1
(cd "$D/ucc8" && sha256sum ./*.deb)
S dpkg --verify unity-control-center libunity-control-center1 && echo "installed files as in the packages"
bash "$D/rows14.sh" open ru
echo "-- a desktop file of a page added, window open"
S cp /usr/share/applications/unity-sound-panel.desktop /usr/share/applications/zz-test14-panel.desktop; sleep 4
bash "$D/rows14.sh" names | grep label
echo "-- and removed"
S rm /usr/share/applications/zz-test14-panel.desktop; sleep 4
bash "$D/rows14.sh" names | grep label
ps -C unity-control-c -o pid=,args=
for p in 788,215 316,545 552,750; do
  bash "$D/rows14.sh" open ru >/dev/null
  ps -eo pid= | sort > /tmp/p14.a
  S python3 "$D/mouse.py" "${p%,*}" "${p#*,}" >/dev/null 2>&1; sleep 6
  echo "-- icon at $p started:"
  for q in $(ps -eo pid= | sort | comm -13 /tmp/p14.a -); do ps -o pid=,args= -p "$q"; done | grep "python3 /\|/usr/bin/[a-z]*-" | grep -v "pages14\|rest14\|mouse.py\|sudo" | cut -c1-110 | tee /tmp/p14.b
  for q in $(awk '/language|printer|software/ && !/dbus/ {print $1}' /tmp/p14.b); do kill "$q" 2>/dev/null; done; sleep 1
done
bash "$D/rows14.sh" close; rm -f /tmp/p14.a /tmp/p14.b
