#!/bin/bash
# way.sh PACKAGE OLDVERSION NEWDEB - target, as root: back to Ubuntu's version and forward again; apt's own words each time
export LC_ALL=C DEBIAN_FRONTEND=noninteractive
echo "== back, simulated"; apt-get install -s --allow-downgrades --no-remove "$1=$2" | grep "^Inst\|^Remv\|upgraded,"
echo "== back"; apt-get install -y -q --allow-downgrades --no-remove "$1=$2" 2>&1 | grep -v "^Get\|^Selecting\|Reading\|^(Reading"; echo "rc ${PIPESTATUS[0]}"; dpkg-query -W "$1"; dpkg -V "$1" && echo "dpkg -V: nothing"
echo "== forward"; apt-get install -y -q --no-remove "$3" 2>&1 | grep "^Setting\|onfig\|upgraded,\|rror"; dpkg-query -W "$1"; dpkg -V "$1" && echo "dpkg -V: nothing"
