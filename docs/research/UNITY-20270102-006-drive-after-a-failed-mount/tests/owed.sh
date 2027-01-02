#!/bin/bash
# owed.sh - target: the rows of UNITY-20270102-006, the drive's icon at y 416 unless a question or Nemo has one above it
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; L=$(cat /tmp/p9loop); K() { bash s.sh python3 kb.py key "$@"; }; P() { S python3 mouse.py 32 ${1:-416}; }
q() { for x in $(bash s.sh xprop -root _NET_CLIENT_LIST | grep -o "0x[0-9a-f]*"); do bash s.sh xprop -id $x WM_CLASS; done | grep -ci '"compiz"'; }
W() { echo "$(date -u +%T) $1: questions $(q), windows $(bash s.sh python3 kb.py wins | grep -c P9SECRET), mounted $(lsblk -rno LABEL,MOUNTPOINT | grep -c "P9SECRET /")"; }
close() { ps -C nemo -o pid= | xargs -r kill; sleep 1; for d in $(ls /dev/mapper/luks-* 2>/dev/null); do S udisksctl unmount -b $(readlink -f $d) >/dev/null 2>&1; done; S udisksctl lock -b $L >/dev/null 2>&1; sleep 3; }
M="org.compiz.unityshell:/org/compiz/profiles/unity/plugins/unityshell/ launch-animation"; C0=$(ps -C compiz -o pid= | tr -d ' ')
echo "== after row 2, mounted"; ps -C nemo -o pid= | xargs -r kill; sleep 1; P; sleep 5; W "pressed, mounted"
close; W "unmounted and locked"; P; sleep 4; W "pressed again"; K esc; sleep 2
echo "== cancelled, pressed at once"; for i in 1 2 3; do P; sleep 3; W "press $i"; K esc; sleep 2; done
echo "== after these cancels the password"; P; sleep 3; K type:p9test enter; sleep 7; W "password given"; close
echo "== wrong password three times, then right"; P; sleep 3; for i in 1 2 3; do K type:wrong enter; sleep 5; W "wrong $i"; [ "$(q)" = 0 ] && { P; sleep 3; }; done; K type:p9test enter; sleep 7; W "right"; close
for v in 0 1 2; do bash s.sh gsettings set $M $v 2>&1 | head -1; echo "== launch animation $v: $(bash s.sh gsettings get $M)"; P; sleep 3; K esc; sleep 2; P; sleep 3; W "second press"; K esc; sleep 2; done; bash s.sh gsettings reset $M
echo "== the drive taken away while the question stands"; P; sleep 3; W "asked"; S losetup -d $L; sleep 4; W "taken away"; losetup -a | grep -c p9
echo "compiz before $C0 now $(ps -C compiz -o pid= | tr -d ' '); crash files of today: $(find /var/crash -name "*compiz*" -newermt "2027-01-02 09:39" | wc -l)"
