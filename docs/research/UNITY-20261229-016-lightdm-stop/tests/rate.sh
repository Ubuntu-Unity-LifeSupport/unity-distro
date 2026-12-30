#!/bin/bash
# rate.sh ROUNDS - target, as mike over ssh: log in (automatic), log out, wait 2, 5 or 10 s at the login screen, stop LightDM; how long does the stop take. One line per trial.
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000
S() { echo 2020 | sudo -S -p "" "$@"; }
for r in $(seq "$1"); do for w in 2 5 10; do
  S systemctl reset-failed lightdm 2>/dev/null; S systemctl start lightdm
  for i in $(seq 60); do ps -C nm-applet -o pid= > /dev/null && break; sleep 1; done; sleep 12
  bash ~/p4/s.sh gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1 > /dev/null 2>&1
  t=$(date +%s.%N); for i in $(seq 200); do ps -C lightdm-gtk-greeter,lightdm-gtk-gre -o pid= > /dev/null && break; sleep 0.1; done
  g=$(date +%s.%N); sleep "$w"
  b=$(date +%s.%N); S systemctl stop lightdm; e=$(date +%s.%N)
  res=$(systemctl show lightdm -p Result --value)
  python3 -c "print('round $r, $w s: login screen after %.1f s, stop took %.1f s, result $res%s' % ($g-$t, $e-$b, '  HANGS' if $e-$b > 20 else ''))"
done; done
S systemctl reset-failed lightdm 2>/dev/null; S systemctl start lightdm; date -u +%T
