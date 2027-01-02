#!/bin/bash
# end9.sh - target: back to the published +unity8, forward to +unity9; new login; idle-delay as before
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export DEBIAN_FRONTEND=noninteractive
bash back8.sh; dpkg-query -W unity-control-center; bash inst9.sh
bash s.sh gsettings set org.gnome.desktop.session idle-delay 300; S systemctl stop p4keyd
S systemctl restart lightdm; sleep 70; date -u +%FT%TZ; echo "failed: $(systemctl --user --failed --no-legend | wc -l)"; ls -l --time-style=+%F_%T /var/crash | grep "2027-01-02_0[4-9]" || echo "no new crash file"
bash s.sh xrandr | grep "\*"
