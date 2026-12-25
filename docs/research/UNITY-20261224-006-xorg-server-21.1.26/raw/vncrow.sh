#!/bin/bash
# vncrow.sh - on builder: the TigerVNC row of UNITY-20261224-006. Keys typed through TigerVNC's Xorg module on target,
# in two layouts with a switch in between, recorded on target as the X server delivers them (xinput test-xi2 --root),
# and compared with what the active keymap says the keys should be.
cd /home/claude/work/a/1224-006 || exit 1
T() { ssh -o ConnectTimeout=5 target "export DISPLAY=:0 LC_ALL=C; $1"; }
ssh -f -N -o ExitOnForwardFailure=yes -L 15900:127.0.0.1:5900 target; sleep 1
T 'echo "server $(dpkg-query -W -f "\${Version}" xserver-xorg-core), module $(dpkg-query -W -f "\${Version}" tigervnc-xorg-extension), Xorg $(pgrep -x Xorg | head -1), vt $(cat /sys/class/tty/tty0/active), compiz $(pgrep -x compiz >/dev/null && echo running || echo no), LockedHint $(loginctl show-session $(loginctl list-sessions --no-legend | awk "\$3==\"mike\" && \$4==\"seat0\"{print \$1}") -p LockedHint --value)"'
round() {  # $1 name, $2 layouts
	T "setxkbmap -layout $2; sleep 1; setxkbmap -query | awk '/layout/{print \"layout now: \" \$2}'; mkdir -p ~/x6/vnc; (timeout 14 xinput test-xi2 --root > ~/x6/vnc/$1.raw 2>&1 &) ; sleep 2"
	python3 vnckeys.py 127.0.0.1 15900 z y a Shift_L+a exclam Alt_L 2>&1 | sed 's/^/   /'
	sleep 11
	T "echo \"keycodes pressed, in order: \$(awk '/RawKeyPress/{p=1} p && /detail:/{print \$2; p=0}' ~/x6/vnc/$1.raw | tr '\n' ' ')\"; echo \"the keymap's keycodes for z, y, a, Shift_L, exclam, Alt_L: \$(for k in z y a Shift_L exclam Alt_L; do xmodmap -pke | awk -v k=\$k '{for(i=4;i<=5;i++) if (\$i==k) {print \$2; exit}}'; done | tr '\n' ' ')\""
}
echo "== round 1, layout us,de"; round r1 us,de
echo "== round 2, layout de,us (the keymap is replaced; y and z change places)"; round r2 de,us
echo "== round 3, back to gb,us"; round r3 gb,us
T 'echo "after: Xorg $(pgrep -x Xorg | head -1), compiz $(pgrep -x compiz >/dev/null && echo running || echo GONE), (EE) lines $(($(grep -c "(EE)" /var/log/Xorg.0.log)-1)), crash files $(ls /var/crash | wc -l), VNC lines in the X log: $(grep -ciE "vnc|Connections:" /var/log/Xorg.0.log)"; grep -iE "Connections: (accepted|closed)|VNCSConnST" /var/log/Xorg.0.log | tail -4 | cut -c1-120; systemctl --user --failed --no-legend'
kill $(ps -eo pid,args | awk '/[s]sh -f -N -o ExitOnForwardFailure=yes -L 15900/{print $1}') 2>/dev/null
