#!/bin/bash
# pkgrows.sh - target, over ssh as mike: the rows of the package unity-indicator-appearance (UNITY-20261229-002); the .deb lies in ~/p4
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; U='app-unity\x2dindicator\x2dappearance@autostart.service'; A=~/.config/autostart/unity-indicator-appearance.desktop
export XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu
py() { bash s.sh python3 -W ignore "$@"; }
p() { ps -eo pid=,args= | grep "[u]nity-indicator-appearance" | grep -v ld-linux | awk '{print $1}' | sort -n | tr '\n' ' '; }
st() { py -c "import sys;sys.path.insert(0,'/home/mike/p4');import brush;print(brush.item(), brush.panel())"; }
u() { systemctl --user show "$U" -p ActiveState -p NRestarts -p Result | tr '\n' ' '; }
login() { S systemctl restart lightdm; sleep 60; bash s.sh gsettings set org.gnome.desktop.session idle-delay 0; }
[ -e $A ] && { echo "the user's own entry is there, stop"; exit 1; }
echo "== before: $(dpkg-query -W unity-indicator-appearance); program $(p); $(st)"
echo "== 1 upgrade inside the session"; S env LC_ALL=C apt-get install -s ./unity-indicator-appearance_1.2build1+unity1_all.deb 2>/dev/null | grep "^Remv\|upgraded,"
S env LC_ALL=C DEBIAN_FRONTEND=noninteractive apt-get install -y -q ./unity-indicator-appearance_1.2build1+unity1_all.deb 2>&1 | tail -3; dpkg-query -W unity-indicator-appearance; grep -c Delay /etc/xdg/autostart/unity-indicator-appearance.desktop
sleep 5; echo "after the upgrade, same session: program $(p); $(st)"
echo "== 2 new login"; login; echo "program $(p); unit $(u); $(st)"
echo "installed file: $(sha256sum < /usr/bin/unity-indicator-appearance | cut -c1-16)  in the .deb: $(dpkg-deb --fsys-tarfile unity-indicator-appearance_1.2build1+unity1_all.deb | tar -xO ./usr/bin/unity-indicator-appearance | sha256sum | cut -c1-16)"
echo "== 3 the theme rows"; py brush.py
echo "== 4 killed, twice"
for r in 1 2; do o=$(p); a=$(date +%s.%N); kill -KILL $(echo $o | cut -d' ' -f1); for i in $(seq 100); do sleep 0.1; n=$(p); [ -n "$n" ] && [ "$n" != "$o" ] && break; done; echo "killed $o-> $n after $(python3 -c "import time;print('%.1f'%(time.time()-$a))") s"; sleep 5; echo "   $(u); $(st)"; sleep 12; done
echo "== 5 switched off by the person, as the page Startup Applications does it"; mkdir -p ~/.config/autostart; sed 's/^NoDisplay=false/NoDisplay=false\nHidden=true/' /etc/xdg/autostart/unity-indicator-appearance.desktop > $A; grep Hidden $A; login; echo "program '$(p)'; unit $(u)"
rm $A; login; echo "switched on again: program $(p); unit $(u); $(st)"
echo "== 6 programs that ended or failed: $(systemctl --user --failed --no-legend | wc -l) failed units"
bash s.sh gsettings set org.gnome.desktop.session idle-delay 300
