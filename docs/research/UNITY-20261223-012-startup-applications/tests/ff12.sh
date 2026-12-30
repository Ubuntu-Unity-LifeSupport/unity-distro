#!/bin/bash
# ff12.sh add|off|soft - target, on the package: Firefox added and a login; switched off by the page and a login; the page Software & Updates
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000
C="bash $HOME/p4/crit.sh click"
F=~/.config/autostart/firefox_firefox.desktop
state() { echo "before the login: Hidden lines in the file of Firefox: $(grep -c Hidden $F)"; bash ~/p4/real12.sh login 75; echo "processes of Firefox: $(ps -eo args= | grep -v "grep\|bash" | grep -c firefox)"; ls -l --time-style=+%T /tmp/e-* 2>/dev/null | cut -d' ' -f6-; }
case $1 in
add) echo "== Firefox added by the page, then a login ($(date +%T))"; bash ~/p4/page.sh 2>/dev/null; $C 295 607; $C 620 590; $C 830 668; sleep 1; state ;;
off) echo "== Firefox switched off by the page, then a login ($(date +%T))"; for q in $(ps -C firefox -o pid= | head -1); do kill "$q"; done; bash ~/p4/page.sh 2>/dev/null; $C 1030 "$2"; sleep 1; state ;;
soft) systemd-run --user --collect --quiet unity-control-center software-properties; sleep 10 ;;
esac
