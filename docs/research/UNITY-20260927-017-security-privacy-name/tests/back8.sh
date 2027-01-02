#!/bin/bash
# back8.sh - target: the published unity-control-center +unity8 again, from the server; search by the whole words of names
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export DEBIAN_FRONTEND=noninteractive; V=15.04.0+23.04.20230220-0ubuntu13+unity8
LC_ALL=C S apt-get install -y -q --no-remove --allow-downgrades unity-control-center=$V libunity-control-center1=$V 2>&1 | grep "upgraded,\|^E:"
echo "dpkg -V: $(S dpkg -V unity-control-center libunity-control-center1)"
