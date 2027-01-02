#!/bin/bash
# way37.sh - target: the five packages of unity back to the published +unity36, and forward to +unity37
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive; O=7.7.1+26.04.20260306-0ubuntu3+unity36; P="unity unity-services unity-schemas unity-uwidgets libunity-core-6.0-9"; date -u +%FT%TZ
echo "== back"; S apt-get install -y -q --no-remove --allow-downgrades $(for p in $P; do echo $p=$O; done) 2>&1 | grep "upgraded,\|^E:"; dpkg-query -W unity; echo "dpkg -V: $(S dpkg -V $P)"
S systemctl restart lightdm; sleep 70; echo "compiz runs: $(ps -C compiz -o pid= | wc -l), failed units $(systemctl --user --failed --no-legend | wc -l)"
echo "== forward"; bash ~/p4/inst37.sh | grep -v "^[0-9a-f]\{64\}"
