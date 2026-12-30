#!/bin/bash
# shell2.sh - guest: start the shell after its clean end; then end it hard (KILL), the service must bring it back; one D-Bus start and one ordinary start after each
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus LC_ALL=C.UTF-8
sed '/^    t = launcher(3)/,/^    run(.xdotool., .key., .Escape.); time.sleep(1); run/d' ~/p1/ex.py > ~/p1/ex2.py; python3 -m py_compile ~/p1/ex2.py || exit 1
pgrep -u mike -x compiz > /dev/null || { systemctl --user start unity7.service; date -u +"%T started: compiz $(pgrep -u mike -x compiz), $(systemctl --user is-active unity7.service)"; sleep 12; }
python3 ~/p1/ex2.py after32start; P=$(pgrep -u mike -x compiz); T=$(date +%s); date -u +"%T KILL to compiz $P"; kill -KILL $P
for i in $(seq 1 100); do sleep 0.3; N=$(pgrep -u mike -x compiz); [ -n "$N" ] && [ "$N" != "$P" ] && break; done; date -u +"%T new compiz $N, unity7.service $(systemctl --user is-active unity7.service), restarts $(systemctl --user show -P NRestarts unity7.service)"; sleep 14
python3 ~/p1/ex2.py after32kill; cat ~/p1/ev/after32start.txt ~/p1/ev/after32kill.txt; ls /var/crash; echo "failed units: $(systemctl --user --failed --no-legend | wc -l)"
