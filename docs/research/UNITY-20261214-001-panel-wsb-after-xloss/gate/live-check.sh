#!/bin/bash
# live-check.sh - UNITY-20261214-001 on target2 from Clean-2 (as mike over ssh): the published unity-session
# 49.4+unity7. Installs the live archive and the Unity stack from it (setup.sh of this card), then prints the candidate,
# the installed version, dpkg -V, the downloaded deb's sha256 and the property check of the covered units. The CB run
# that follows is cold-first.sh 1 LIVE from builder (its result line and the journal analysis go to live-02-session.txt).
set -u
V=49.4+unity7
echo "== install $(date -u +%FT%TZ), boot $(uptime -s)"
bash /home/mike/p1/setup.sh > /home/mike/p1/setup.log 2>&1
grep -E 'dirty|rc=' /home/mike/p1/setup.log | sed 's/^/ /'
apt-cache policy unity-session | sed -n '1,3p' | sed 's/^/  /'
dpkg-query -W unity-session unity unity-settings-daemon | sed 's/^/  /'
sudo dpkg -V unity-session; echo "  dpkg -V unity-session rc=$?"
sha256sum /var/cache/apt/archives/unity-session_${V}_all.deb | sed 's/^/  /'
export XDG_RUNTIME_DIR=/run/user/1000
systemctl --user daemon-reload
for u in bamfdaemon unity-panel-service unity-settings-daemon indicator-keyboard 'app-onboard\x2dautostart@autostart'; do
  echo "  $u: $(systemctl --user show -p RestartPreventExitStatus -p Restart "$u.service" | tr '\n' ' ')"
done
