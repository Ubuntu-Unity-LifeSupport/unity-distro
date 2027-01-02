#!/bin/bash
# live.sh PACKAGE OLDVERSION - target: back to Ubuntu's version, then the ordinary upgrade of the whole system from the server; the downloaded file's sha256
S() { echo 2020 | sudo -S -p "" "$@"; }
export LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive
date -u +%FT%TZ
S apt-get -q update 2>&1 | grep -i "^Err\|^W:\|^E:\|lifesupport\|8580\|^Get.*unity" | head -5
S apt-get install -y -q --allow-downgrades --no-remove "$1=$2" 2>&1 | grep "upgraded,\|^E:"
echo "before: $(dpkg-query -W "$1")"
S apt-get clean
S apt-get -s dist-upgrade | grep "^Inst\|^Remv\|upgraded,"
S apt-get install -y -q --download-only --only-upgrade "$1" 2>&1 | grep "^Get\|^E:"
sha256sum /var/cache/apt/archives/"$1"_*.deb
S apt-get dist-upgrade -y -q 2>&1 | grep "upgraded,\|^Setting up\|^E:"
echo "after: $(dpkg-query -W "$1")"; echo "dpkg -V: $(S dpkg -V "$1" || true)"
apt-cache policy "$1" | head -6
