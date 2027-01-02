#!/bin/bash
# uttrows.sh STEP - target, over ssh as mike: the rows of the package unity-tweak-tool (UNITY-20261223-010); pictures are taken between the steps from the VirtualBox host
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu
g() { for k in "interface gtk-theme" "interface icon-theme" "wm.preferences theme"; do printf '%s=%s ' "$k" "$(bash s.sh gsettings get org.gnome.desktop.$k)"; done; echo; }
run() { (setsid bash s.sh "$@" > /dev/null 2>&1 &); }
stop() { ps -C nemo,soffice.bin,firefox,xterm -o pid= | xargs -r kill; ps -eo pid=,args= | grep "[u]nity-tweak-tool" | awk '{print $1}' | xargs -r kill; sleep 2; }
case $1 in
install) echo "before: $(dpkg-query -W unity-tweak-tool)"; S env LC_ALL=C DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-remove ./unity-tweak-tool_0.0.7+-0ubuntu12+unity1_all.deb 2>&1 | grep "^Setting\|upgraded,\|rror"; dpkg-query -W unity-tweak-tool
  F=usr/lib/python3/dist-packages/UnityTweakTool/section/spaghetti/theme.py; echo "theme.py installed $(sha256sum < /$F | cut -c1-16), in the .deb $(dpkg-deb --fsys-tarfile unity-tweak-tool_0.0.7+-0ubuntu12+unity1_all.deb | tar -xO ./$F | sha256sum | cut -c1-16)"
  bash s.sh gsettings set org.gnome.desktop.session idle-delay 0; g;;
open) ps -C update-notifier -o pid= | xargs -r kill; (setsid bash s.sh unity-tweak-tool -a > /tmp/utt.log 2>&1 &); sleep 9; LC_ALL=C.UTF-8 bash s.sh python3 kb.py wins; cat /tmp/utt.log;;
click) S python3 mouse.py 123 "$2"; sleep 4; g; tail -3 /tmp/utt.log;;
apps) stop; run soffice --writer --norestore; sleep 15; run firefox; sleep 20; LC_ALL=C.UTF-8 bash s.sh python3 kb.py wins;;
front) bash s.sh python3 kb.py key "$2"; sleep 3;;
stop) stop; g;;
login) stop; S systemctl restart lightdm; sleep 60; g; bash s.sh gsettings set org.gnome.desktop.session idle-delay 0; ps -C update-notifier -o pid= | xargs -r kill; run nemo /home/mike; sleep 5;;
lock) XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0 dm-tool lock; sleep 8; loginctl list-sessions --no-legend;;
default) S python3 mouse.py 137 703; sleep 4; g; tail -3 /tmp/utt.log;;
end) stop; for k in "interface icon-theme" "wm.preferences theme" "interface gtk-theme"; do bash s.sh gsettings reset org.gnome.desktop.$k; done; bash s.sh gsettings set org.gnome.desktop.session idle-delay 300; g; systemctl --user --failed --no-legend;;
esac
