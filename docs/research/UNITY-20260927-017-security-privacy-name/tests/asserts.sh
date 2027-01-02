#!/bin/bash
# asserts.sh - target: pageback.sh with the published +unity8 and with +unity9; the failed assertions of System Settings in the journal, counted
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1
echo 2020 | sudo -S -p "" systemctl restart lightdm; sleep 65; bash s.sh gsettings set org.gnome.desktop.session idle-delay 0
for v in 8 9; do
  [ $v = 8 ] && bash back8.sh >/dev/null || bash inst9.sh >/dev/null
  t=$(date +"%F %T"); bash pageback$([ $v = 8 ] && echo 8).sh | grep "unity-control\|^--"; bash rows14.sh close; sleep 1
  S journalctl -q --no-pager -o cat --since "$t" -t unity-control-center | sort | uniq -c
done
bash s.sh gsettings set org.gnome.desktop.session idle-delay 300
