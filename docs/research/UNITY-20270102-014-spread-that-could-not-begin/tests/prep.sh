#!/bin/bash
# prep.sh - target: Pluma with two windows, an xterm in front; for the row of UNITY-20270102-014
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; mkdir -p crash-kept; S mv /var/crash/_usr_bin_compiz.1000.crash crash-kept/013-trial-20270102-1306.crash 2>/dev/null
S systemctl is-active p4keyd >/dev/null || S systemd-run --quiet --unit=p4keyd python3 /home/mike/p4/keyd.py 1000; sleep 1; bash s.sh gsettings set org.gnome.desktop.session idle-delay 0
ps -C pluma,xterm,update-notifier -o pid= | xargs -r kill; sleep 1
for i in 1 2; do (bash s.sh pluma --new-window > /dev/null 2>&1 &); sleep 4; done; (bash s.sh xterm -geometry 70x18+500+80 > /dev/null 2>&1 &); sleep 4
echo "compiz $(ps -C compiz -o pid= | tr -d ' ') unity $(dpkg-query -W -f '${Version}' unity | sed 's/.*+/+/') plugin $(sha256sum < /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8)"; bash s.sh python3 kb.py wins | tail -5
