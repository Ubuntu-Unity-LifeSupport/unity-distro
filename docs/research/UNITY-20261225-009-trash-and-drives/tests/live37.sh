#!/bin/bash
# live37.sh - target: back to the published +unity36, the ordinary upgrade of the whole system from the server, a new login, the running plugin
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive; O=7.7.1+26.04.20260306-0ubuntu3+unity36; P="unity unity-services unity-schemas unity-uwidgets libunity-core-6.0-9"; date -u +%FT%TZ
grep -B2 -A3 "xpathselect" /var/log/apt/history.log | tail -6; S apt-get remove -y -q libxpathselect1.4v5 2>&1 | grep "upgraded,\|Removing\|^E:"
S apt-get -q update 2>&1 | grep "^Err\|^E:"
echo "== back"; S apt-get install -y -q --no-remove --allow-downgrades $(for p in $P; do echo $p=$O; done) 2>&1 | grep "upgraded,\|^E:"; dpkg-query -W unity
S apt-get clean; echo "== dist-upgrade"; S apt-get -s dist-upgrade | grep "^Inst\|^Remv\|upgraded," | cut -c1-90
S apt-get dist-upgrade -y -q --download-only 2>&1 | grep "^E:"; sha256sum /var/cache/apt/archives/unity_*.deb /var/cache/apt/archives/libunity-core*.deb
S apt-get dist-upgrade -y -q 2>&1 | grep "upgraded,\|^Setting up\|^E:"; echo "dpkg -V: $(S dpkg -V $P)"
S systemctl restart lightdm; sleep 75; p=$(ps -C compiz -o pid= | tr -d ' '); F=$(S grep -om1 "/usr[^ ]*libunityshell.so" /proc/$p/maps); echo "compiz $p plugin $(sha256sum < $F | cut -c1-16)"
cd ~/p4; bash rows37.sh prep; bash rows37.sh r1; bash rows37.sh r5; bash rows37.sh end
