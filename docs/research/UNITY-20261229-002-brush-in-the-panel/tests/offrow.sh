#!/bin/bash
# offrow.sh - target, over ssh as mike: the brush switched off with the small file that the page Startup Applications writes; new login; the file away, new login
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; A=~/.config/autostart/unity-indicator-appearance.desktop; U='app-unity\x2dindicator\x2dappearance@autostart.service'
b() { ps -eo pid=,args= | grep "[u]nity-indicator-appearance" | grep -v ld-linux | awk '{print $1}' | tr '\n' ' '; }
[ -e $A ] && { echo "the user's own entry is there, stop"; exit 1; }
mkdir -p ~/.config/autostart; printf '[Desktop Entry]\nType=Application\nName=Unity Indicator Appearance\nHidden=true\nX-Unity-Autostart-Off=true\n' > $A; cat $A
S systemctl restart lightdm; sleep 75; echo "off: program '$(b)', unit $(systemctl --user show "$U" -p ActiveState -p LoadState | tr '\n' ' ')"
rm $A; S systemctl restart lightdm; sleep 75; echo "on again: program '$(b)', unit $(systemctl --user show "$U" -p ActiveState -p LoadState | tr '\n' ' ')"
