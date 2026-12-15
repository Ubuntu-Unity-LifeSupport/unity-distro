#!/bin/bash
# modes.sh - UNITY-20261214-002, DC condition 5, on target2 (as mike over ssh, sudo): for im-config modes none and fcitx5
# (fcitx5 installed from the archive for this; im-config 0.62 has no mode for fcitx 4), and then ibus again, set the user's mode with
# `im-config -n MODE`, start a fresh session with `systemctl restart lightdm`, and when compiz is 60 s old report the
# session's GTK_IM_MODULE/XMODIFIERS (compiz environment), every ibus-daemon and fcitx exec since the restart with its
# parent (exec trace), and the running ibus-daemon and fcitx processes.
set -u
for m in none fcitx5 ibus; do
  im-config -n "$m" > /dev/null 2>&1
  F=$(ls -t /var/log/t002/execs-*.txt | head -1); n0=$(wc -l < "$F")
  sudo systemctl restart lightdm; sleep 10
  until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 60 ]; do sleep 5; done
  echo "== mode $m $(date -u +%FT%TZ); u-s-d $(dpkg-query -W -f='${Version}' unity-settings-daemon); ~/.xinputrc: $(grep -v '^#' ~/.xinputrc 2>/dev/null | tr '\n' ' ')"
  echo "   session env: $(tr '\0' '\n' < /proc/$p/environ | grep -E '^(GTK_IM_MODULE|XMODIFIERS)=' | tr '\n' ' ')"
  tail -n +$((n0 + 1)) "$F" | grep -E "argv: [^ ]*(ibus-daemon|fcitx5?)( |$)" | sed 's/^/   /'
  echo "   running: ibus-daemon $(pgrep -x ibus-daemon | tr '\n' ' ') fcitx5 $(pgrep -x fcitx5 | tr '\n' ' ')"
  echo "RESULT mode=$m: ibus-daemon execs $(tail -n +$((n0 + 1)) "$F" | grep -c 'argv: [^ ]*ibus-daemon'), by dbus-daemon $(tail -n +$((n0 + 1)) "$F" | grep 'argv: [^ ]*ibus-daemon' | grep -c pcomm=dbus-daemon), running ibus-daemon $(pgrep -x ibus-daemon | wc -l)"
done
