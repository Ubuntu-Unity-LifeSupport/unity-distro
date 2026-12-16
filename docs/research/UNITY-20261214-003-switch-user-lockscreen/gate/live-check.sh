#!/bin/bash
# live-check.sh - UNITY-20261214-003 on target2 from Clean-2 (as mike over ssh): the published indicator-session
# 17.3.20+21.10.20210613.1-0ubuntu5+unity2. Installs the live archive and the Unity stack from it (setup.sh of this card,
# which installs indicator-session from the archive), creates the test user t003u2 "Test Two", then prints the candidate,
# the installed version, dpkg -V and the downloaded deb's sha256. The session checks that follow are fix/state.sh and
# fix/lockswitch.sh after a cold boot (their output goes to live-02-session.txt).
set -u
V=17.3.20+21.10.20210613.1-0ubuntu5+unity2
echo "== install $(date -u +%FT%TZ), boot $(uptime -s)"
bash /home/mike/p1/setup.sh > /home/mike/p1/setup.log 2>&1
grep -E 'dirty|rc=' /home/mike/p1/setup.log | sed 's/^/ /'
apt-cache policy indicator-session | sed -n '1,3p' | sed 's/^/  /'
dpkg-query -W indicator-session unity unity-session | sed 's/^/  /'
sudo dpkg -V indicator-session; echo "  dpkg -V indicator-session rc=$?"
sha256sum /var/cache/apt/archives/indicator-session_${V}_amd64.deb | sed 's/^/  /'
sudo useradd -m -s /bin/bash -c "Test Two" t003u2 && echo "t003u2:2020" | sudo chpasswd && echo "  test user t003u2 created"
