#!/bin/bash
# inst38.sh - target: the packaged plugin of +unity37 back, then the five built packages of +unity38 (B's gate build) with nux from the server; the running plugin against the .deb after a new login
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive; V=7.7.1+26.04.20260306-0ubuntu3+unity38; date -u +%FT%TZ
F=/usr/lib/x86_64-linux-gnu/compiz/libunityshell.so; S cp -p p006.orig $F.new; S mv $F.new $F; echo "dpkg -V before: $(S dpkg -V unity)"; rm -f p006.orig
S apt-get update -q 2>&1 | grep "^Err\|^E:"; echo "nux before: $(dpkg-query -W -f '${Version}' libnux-4.0-0)"
cd u38; S apt-get install -y -q --no-remove ./unity_${V}_amd64.deb ./unity-services_${V}_amd64.deb ./unity-schemas_${V}_all.deb ./unity-uwidgets_${V}_all.deb ./libunity-core-6.0-9_${V}_amd64.deb 2>&1 | grep "upgraded,\|^E:\|^Setting up\|^Get"
echo "nux after: $(dpkg-query -W -f '${Version}' libnux-4.0-0)"; sha256sum *.deb; echo "dpkg -V: $(S dpkg -V unity unity-services unity-schemas unity-uwidgets libunity-core-6.0-9 libnux-4.0-0)"
S systemctl restart lightdm; sleep 75; p=$(ps -C compiz -o pid= | tr -d ' '); echo "compiz $p plugin $(sha256sum < $F | cut -c1-16), in the .deb $(dpkg-deb --fsys-tarfile unity_${V}_amd64.deb | tar -xO .$F | sha256sum | cut -c1-16); deleted maps of libraries: $(S grep '(deleted)' /proc/$p/maps | grep -c '\.so')"
