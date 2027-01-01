#!/bin/bash
# r6.sh - target, as mike over ssh, row R6: the package is upgraded in the running session with the entries of r4.py there
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1
export LC_ALL=C
S cp -p /var/crash/_usr_lib_x86_64-linux-gnu_cinnamon-session_cinnamon-session-binary.1000.crash /root/u14-test-crash 2>/dev/null
bash s.sh python3 r4.py put; bash login.sh; a=$(wc -l < argv8.out); m=$(ps -eo pid=,args= | awk '/[c]innamon-session-binary/{print $1}' | head -1)
S env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove ./u15/*.deb 2>&1 | grep "upgraded,\|^E\|rror"
bash s.sh systemctl --user daemon-reload; sleep 10
echo "after the upgrade and a reload in the session: started before $a, now $(wc -l < argv8.out); session manager $m $([ -d /proc/$m ] && echo lives || echo GONE)"
rm -f argv8.out; bash login.sh; bash s.sh python3 r4.py check "first login after the upgrade" | grep "!!\|right"
bash s.sh python3 r4.py clean
