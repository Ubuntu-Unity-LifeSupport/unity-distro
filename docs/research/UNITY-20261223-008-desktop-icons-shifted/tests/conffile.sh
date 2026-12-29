#!/bin/bash
# conf.sh - target, AS ROOT: what dpkg does with an autostart entry switched
# off by hand (Hidden=true) when +unity17 comes over +unity16; ends with
# +unity16 and the entry as shipped
export LC_ALL=C
c=/etc/xdg/autostart/nemo-unity-autostart.desktop
d=/home/mike/p4
start() {
  echo "== $1"
  cp "$d/entry16" "$c"; rm -f "$c.dpkg-dist"
  dpkg -i $d/unity-session_49.4+unity16_all.deb > /dev/null 2>&1
  printf 'Hidden=true\n' >> "$c"
}
after() { grep -n "Exec\|Hidden" "$c"; ls /etc/xdg/autostart | grep dpkg; dpkg-query -W -f '${Version} ${Status}\n' unity-session; }
start "terminal, the person presses Enter"
(sleep 12; echo; sleep 8) | timeout 60 script -qec "dpkg -i $d/unity-session_49.4+unity17_all.deb" /dev/null | tr -d '\r' | grep -v "^(Reading"
after
start "terminal, the person answers Y"
(sleep 12; echo Y; sleep 8) | timeout 60 script -qec "dpkg -i $d/unity-session_49.4+unity17_all.deb" /dev/null | tr -d '\r' | grep "DEFAULT\|default=N\|Installing"
after
start "no terminal, --force-confdef --force-confold"
DEBIAN_FRONTEND=noninteractive dpkg --force-confdef --force-confold -i $d/unity-session_49.4+unity17_all.deb < /dev/null 2>&1 | grep "==>"
after
echo "== put back"
cp "$d/entry16" "$c"; rm -f "$c".dpkg-*
dpkg -i $d/unity-session_49.4+unity16_all.deb > /dev/null 2>&1; echo rc=$?
after
dpkg -V unity-session
