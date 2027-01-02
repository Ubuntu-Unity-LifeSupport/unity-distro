#!/bin/bash
# rows37.sh prep|r7|r5|r1|r2|r3|r3b|r4|r6|r8|r9|end - target, session of mike, 1280x800, a terminal over ssh; unity with the repair of UNITY-20261225-009.
# The requests to Nemo are counted on the session bus by dbus-monitor; files are test files of this script only.
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8 XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu
K() { bash s.sh python3 kb.py key "$@"; }; G() { bash s.sh gsettings "$@"; }; n() { bash s.sh gio list trash: | wc -l; }
w() { bash s.sh python3 kb.py wins | grep -c Корзина; }; W() { bash s.sh python3 kb.py wins | sed 's/^..//' | grep -v '^$\|Рабочий стол' | paste -sd'|'; }
put() { for i in $(seq 1 "$1"); do f=~/p9-$2-$i.txt; echo test > "$f"; bash s.sh gio trash "$f"; done; }
killnemo() { ps -C nemo -o pid= | xargs -r kill; sleep 2; }
mon() { : > /tmp/r37.bus; (bash s.sh dbus-monitor --session "type='method_call',interface='org.Nemo.FileOperations'" > /tmp/r37.bus 2>&1 &); sleep 1.5; }
req() { grep -c "member=EmptyTrash" /tmp/r37.bus; }; monend() { ps -C dbus-monitor -o pid= | xargs -r kill; }
menu() { S python3 rclick.py 32 768; sleep 1; S python3 mouse.py 165 767; }
until_req() { for i in $(seq 1 100); do [ "$(req)" -gt 0 ] && break; sleep .2; done; }
echo "== $1 $(date -u +%FT%TZ) $(dpkg-query -W unity | tr '\t' ' ')"
case $1 in
prep) sed 's/ev((1, 272, 1)); ev((1, 272, 0))/ev((1, 273, 1)); ev((1, 273, 0))/' mouse.py > rclick.py; grep -c 273, rclick.py; S systemctl stop p4keyd 2>/dev/null; S systemd-run --quiet --unit=p4keyd python3 /home/mike/p4/keyd.py 1000
  G set org.gnome.desktop.session idle-delay 0; echo "trash holds $(n) files; question in Nemo: $(G get org.nemo.preferences confirm-trash); vt $(cat /sys/class/tty/tty0/active)"; killnemo; W;;
r7) [ "$(n)" = 0 ] || { echo "the trash is not empty, stop"; exit 1; }; G set org.nemo.preferences confirm-trash false
  for r in 1 2 3 4 5; do killnemo; put 3 a$r; b=$(n); mon; t=$(date +%s.%N); menu; until_req; d=$(python3 -c "print('%.1f' % ($(date +%s.%N)-$t))"); sleep 1; m=$(n); put 2 b$r; sleep 20
    echo "$r: files $b; request after $d s with the clicks; 1 s later $m; two files put in then; 20 s later $(n) there; requests $(req)"; monend; bash s.sh gio trash --empty; done
  G reset org.nemo.preferences confirm-trash; echo "question again: $(G get org.nemo.preferences confirm-trash)";;
r5) for r in 1 2 3 4 5; do for a in no yes; do killnemo; put 5 c$r$a; mon; menu; until_req; sleep 2; q=$(W); [ $a = no ] && K esc || { K tab; K enter; }; sleep 2; echo "$r $a: windows '$q'; files after the answer $(n); requests $(req)"; monend; bash s.sh gio trash --empty; done; done;;
r1) c=0; for i in $(seq 1 10); do b=$(w); K super+t; for x in $(seq 1 25); do [ "$(w)" -gt "$b" ] && break; sleep .2; done; [ "$(w)" -gt "$b" ] && c=$((c+1)); K alt+f4; sleep 3; done; echo "Super+T, closed at once, 3 s pause: $c of 10 opened"
  c=0; for i in $(seq 1 6); do b=$(w); K super+t; for x in $(seq 1 25); do [ "$(w)" -gt "$b" ] && break; sleep .2; done; [ "$(w)" -gt "$b" ] && c=$((c+1)); sleep 5; K alt+f4; sleep 3; done; echo "open for 5 s: $c of 6 opened";;
r2) c=0; for i in $(seq 1 10); do b=$(w); S python3 mouse.py 32 768; for x in $(seq 1 15); do [ "$(w)" -gt "$b" ] && break; sleep .2; done; [ "$(w)" -gt "$b" ] && c=$((c+1)); K alt+f4; sleep 3; done; echo "by mouse: $c of 10 opened";;
r3) for i in 1 2 3 4 5; do killnemo; S python3 dbl.py 32 768; sleep 5; echo "double click $i: windows of the trash $(w)"; done; killnemo;;
r3b) for i in 1 2 3 4 5; do killnemo; (bash s.sh nemo /home/mike/p4 > /dev/null 2>&1 &); sleep 4; (bash s.sh gedit > /dev/null 2>&1 &); sleep 0.1; S python3 dbl.py 32 768 & sleep 1.7; [ $((i%2)) = 1 ] && ps -C nemo -o pid= | head -0; K alt+f4; wait; sleep 4; echo "double click $i, another window closed meanwhile: windows of the trash $(w); all: $(W)"; done; killnemo;;
r4) killnemo; K super+t; (bash s.sh nemo /home/mike/p4 > /dev/null 2>&1 &); sleep 5; echo "another window of Nemo while the trash starts: $(W)"; K super+t; sleep 4; echo "pressed again: trash windows $(w)"; killnemo
  (bash s.sh nemo /home/mike/p4 > /dev/null 2>&1 &); sleep 4; K super+t; sleep 4; echo "an older window of Nemo is open: $(W)"; killnemo;;
r6) killnemo; put 3 d; mon; menu; until_req; sleep 2; echo "question: $(W)"; menu; sleep 4; echo "chosen a second time: windows $(W); files $(n); requests $(req)"; K esc; sleep 1; K esc; sleep 2; echo "answered no: files $(n); windows $(W)"; monend; bash s.sh gio trash --empty; killnemo;;
r8) killnemo; put 3 e; (bash s.sh nemo /home/mike/p4 > /dev/null 2>&1 &); sleep 4; mon; p=$(ps -C nemo -o pid= | xargs); kill -STOP $p; t=$(date "+%F %T"); menu; sleep 20; kill -CONT $p; sleep 5; echo "Nemo stopped by the tester for 20 s: requests $(req); files $(n); windows $(W)"; S journalctl -q --no-pager -o cat --since "$t" | grep -i "trash\|nemo" | head -4 | cut -c1-200; monend; bash s.sh gio trash --empty; killnemo;;
r9) P=org.compiz.unityshell:/org/compiz/profiles/unity/plugins/unityshell/; for m in 0 2; do G set $P launch-animation $m; sleep 20; c=0; for i in 1 2 3; do b=$(w); K super+t; for x in $(seq 1 25); do [ "$(w)" -gt "$b" ] && break; sleep .2; done; [ "$(w)" -gt "$b" ] && c=$((c+1)); K alt+f4; sleep 4; done; echo "launch animation $m: $c of 3 opened"; done; G reset $P launch-animation; sleep 5; echo "launch animation $(G get $P launch-animation)";;
end) killnemo; rm -f p9-*.txt; S systemctl stop p4keyd; G set org.gnome.desktop.session idle-delay 300; echo "question $(G get org.nemo.preferences confirm-trash); files $(n)";;
esac
