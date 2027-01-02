# back2.sh - target, over ssh as mike (UNITY-20261229-011, two rows left): unity-indicator-appearance without the Delay line, so that systemd starts it; each process killed by SIGKILL; does it come back?
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4; A=~/.config/autostart/unity-indicator-appearance.desktop; U='app-unity\x2dindicator\x2dappearance@autostart.service'
ls -l $A 2>/dev/null && { echo "a user's file is there, stop"; exit 1; }
login() { S systemctl restart lightdm; sleep 60; bash s.sh gsettings set org.gnome.desktop.session idle-delay 0; }
u() { systemctl --user show "$U" -p ActiveState -p SubState -p NRestarts -p ExitType -p Restart | tr '\n' ' '; }
p() { ps -eo pid=,ppid=,comm=,args= | grep "[u]nity-indicator-appearance" | awk '{print "     " $1, $2, $3, $4, $5, $6}'; }
shown() { XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu bash s.sh python3 -c "import sys;sys.path.insert(0,'/home/mike/p4');import brush;print('     ', brush.item(), brush.panel())"; }
mkdir -p ~/.config/autostart; grep -v "^X-GNOME-Autostart-Delay" /etc/xdg/autostart/unity-indicator-appearance.desktop > $A
login; echo "login without Delay: $(u)"; p; shown
kill1() { # NAME PID
  a=$(date +%s.%N); kill -KILL $2; for i in $(seq 150); do sleep 0.1; n=$(ps -eo pid=,args= | grep "[u]nity-indicator-appearance" | awk '{print $1}' | tail -1); [ -n "$n" ] && [ "$n" -gt "$M" ] && break; done
  echo "-- killed $1 ($2): new process after $(python3 -c "import time;print('%.1f'%(time.time()-$a))") s ($([ -n "$n" ] && [ "$n" -gt "$M" ] && echo yes || echo NONE in 15 s)); $(u)"; sleep 3; p; shown; }
for r in 1 2; do for w in wrapper child; do
  L=$(ps -eo pid=,args= | grep "[u]nity-indicator-appearance" | awk '{print $1}' | sort -n); M=$(echo "$L" | tail -1)
  [ "$(echo "$L" | wc -l)" -gt 1 ] || { echo "only one process, $w"; }
  [ $w = wrapper ] && kill1 wrapper $(echo "$L" | head -1) || kill1 child $M; sleep 12
done; done
echo "-- logout: does it come back while the session ends?"; T=$(date +%s); rm $A; rmdir ~/.config/autostart 2>/dev/null; login
S journalctl -q --no-pager -o short-precise --since "@$T" _UID=1000 | grep -i "indicator.*appearance" | cut -c1-200 | head -12
echo "file away again: $(ls ~/.config/autostart 2>/dev/null | grep -c appearance); $(u)"; p; shown; bash s.sh gsettings set org.gnome.desktop.session idle-delay 300
