#!/bin/bash
# login.sh - target, as mike over ssh: a new login by a restart of lightdm; waits until cinnamon-session's programs run, then 15 s
echo 2020 | sudo -S -p "" systemctl restart lightdm
sleep 8
for w in $(seq 1 110); do ps -C nemo-desktop -o pid= | grep -q . && break; sleep 1; done
sleep 15
echo "$(date -u +%T) login after $((w + 23)) s, cinnamon-session $(dpkg-query -W -f '${Version}' cinnamon-session)"
