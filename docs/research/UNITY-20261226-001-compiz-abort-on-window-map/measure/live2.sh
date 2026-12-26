#!/bin/bash
# live2.sh - builder (UNITY-20261226-001): live check of the published compiz +unity4 on target: smoke before, install
# from the repository (simulation first, --no-remove), hashes of the fetched files against the tested build, new login,
# stack comparison, smoke after, the popup windows row.
cd /home/claude/work/a/private-1226-001 || exit 1
chk() { echo "-- step $1 $(date -u +%T)"; test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present, stopping before $1"; exit 3; }; }
V=1:0.9.14.2+25.10.20250930-0ubuntu3+unity4; P="compiz=$V compiz-core=$V compiz-gnome=$V compiz-plugins-default=$V libcompizconfig0=$V libdecoration0t64=$V"
chk smoke-before; (cd /home/claude/unity-distro && bash scripts/smoke.sh target > /home/claude/work/a/private-1226-001/rows/live-smoke-before.txt 2>&1; echo "smoke rc $?")
chk install
timeout 600 ssh target "touch ~/.dirty; sudo apt-get update 2>&1 | tail -1; apt-cache policy compiz-core | sed -n 2,3p; sudo apt-get install -s --no-remove $P 2>&1 | grep -i 'upgraded\|^Remv\|^Inst' ; sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-remove $P 2>&1 | grep -i 'upgraded\|^E:'; cd /var/cache/apt/archives && sha256sum compiz_*unity4_all.deb compiz-core_*unity4_amd64.deb compiz-gnome_*unity4_amd64.deb compiz-plugins-default_*unity4_amd64.deb libcompizconfig0_*unity4_amd64.deb libdecoration0t64_*unity4_amd64.deb" > rows/live-install.txt 2>&1 || { echo "FAILED install"; cat rows/live-install.txt; exit 4; }
cut -c1-170 rows/live-install.txt
echo "fetched files equal to the tested build: $(diff <(grep '^[0-9a-f]\{64\}' rows/live-install.txt | sed 's/  [0-9]*%3a/  /; s/%2b/+/g' | sort) <(sort rows/debs-sha256-builder.txt) > /dev/null && echo yes || echo NO)"
chk login; timeout 300 ssh target 'bash ~/p4/relogin.sh 2>&1 | tail -1 | cut -c1-110; echo "compiz-core $(dpkg-query -W -f "\${Version}" compiz-core); compiz age $(ps -o etimes= -p $(pidof compiz)) s; deleted library maps: $(sudo grep "(deleted)" /proc/$(pidof compiz)/maps | grep -c "\.so")"'
(cd /home/claude/unity-distro && python3 /home/claude/coordinator/tools/stackcmp.py target | tail -4) | tee rows/live-stackcmp.txt
chk smoke-after; sleep 65; (cd /home/claude/unity-distro && bash scripts/smoke.sh target > /home/claude/work/a/private-1226-001/rows/live-smoke-after.txt 2>&1; echo "smoke rc $?"); echo "smoke diff lines: $(diff rows/live-smoke-before.txt rows/live-smoke-after.txt | grep -c '^[<>]')"; diff rows/live-smoke-before.txt rows/live-smoke-after.txt | head -6
chk popups; timeout 120 scp -q regress3.py target:p4/; timeout 120 ssh target 'cd ~/p4; export DISPLAY=:0 LC_ALL=C DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus; pidof unity-control-center >/dev/null || (setsid unity-control-center >/dev/null 2>&1 & sleep 4); python3 regress3.py rf' > rows/regress3-rf-live-unity4.txt 2>&1; cut -c1-200 rows/regress3-rf-live-unity4.txt
echo "done $(date -u +%T)"
