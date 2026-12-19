#!/bin/bash
# ikloop.sh N - UNITY-20261215-006 on target (as mike over ssh, sudo): N rounds of ikhang.sh. Before each round
# `systemctl restart lightdm` gives a fresh autologin session (the previous one was logged out); odd rounds run the
# plain case, even rounds first repeat the preamble of UNITY-20261214-002 hangseq.sh (kill ibus-daemon, start
# `ibus-daemon -drx` from ssh, kill it, restart lightdm). The session must be 60 s old before each step.
set -u
N=${1:?N}
waitsess() { until p=$(pgrep -u mike -x compiz | head -1) && [ -n "$p" ] && [ "$(ps -o etimes= -p $p)" -ge 60 ]; do sleep 5; done; }
envsess() { cp=$(pgrep -u mike -x compiz | head -1); export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)='); }
for r in $(seq 1 $N); do
  for p in $(pgrep -u mike -x ibus-daemon); do grep -q "session-.*scope" /proc/$p/cgroup && [ "$(sed -n 's|^0::||p' /proc/$p/cgroup)" = "$(sed -n 's|^0::||p' /proc/$$/cgroup)" ] && kill $p; done
  sudo systemctl restart lightdm; sleep 10; waitsess
  if [ $((r % 2)) = 0 ]; then
    envsess
    echo "   round L$r preamble: kill ibus-daemon $(pgrep -u mike -x ibus-daemon | tr '\n' ' '), start ibus-daemon -drx"
    for p in $(pgrep -u mike -x ibus-daemon); do kill $p; done; sleep 2
    setsid ibus-daemon -drx > /dev/null 2>&1 < /dev/null; sleep 8
    for p in $(pgrep -u mike -x ibus-daemon); do kill $p; done
    sudo systemctl restart lightdm; sleep 10; waitsess
  fi
  /home/mike/ikhang.sh L$r
done
sudo systemctl restart lightdm
echo "== loop done $(date -u +%FT%TZ)"
