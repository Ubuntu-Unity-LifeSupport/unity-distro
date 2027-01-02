#!/bin/bash
# inst37.sh - target: the five installed packages of unity from the built files; the running plugin against the .deb after a new login
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4/u37 || exit 1; export LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive; V=7.7.1+26.04.20260306-0ubuntu3+unity37; date -u +%FT%TZ
S apt-get install -y -q --no-remove ./unity_${V}_amd64.deb ./unity-services_${V}_amd64.deb ./unity-schemas_${V}_all.deb ./unity-uwidgets_${V}_all.deb ./libunity-core-6.0-9_${V}_amd64.deb 2>&1 | grep "upgraded,\|^E:"
dpkg-query -W -f '${Package} ${Version} ${Status}\n' | grep "+unity37"; sha256sum *.deb; echo "dpkg -V: $(S dpkg -V unity unity-services unity-schemas unity-uwidgets libunity-core-6.0-9)"
S systemctl restart lightdm; sleep 75; p=$(ps -C compiz -o pid= | tr -d ' '); F=$(S grep -o "/usr[^ ]*libunityshell.so" /proc/$p/maps | sort -u)
echo "compiz $p maps $F $(sha256sum < $F | cut -c1-16), in the .deb $(dpkg-deb --fsys-tarfile unity_${V}_amd64.deb | tar -xO .$F | sha256sum | cut -c1-16); deleted maps: $(S grep -c '(deleted)' /proc/$p/maps)"
