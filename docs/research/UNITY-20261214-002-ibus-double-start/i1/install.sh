#!/bin/bash
# install.sh - UNITY-20261214-002 I1 tests on target2 (as mike over ssh), after setup.sh and trace/install.sh on
# Clean-2: installs the built unity-settings-daemon +unity19 debs from ~/p1/usd with dpkg -i, and ibus-m17n from the
# archive (an ibus engine for the input-source checks). Prints the sha256 and the installed versions.
set -u
cd ~/p1/usd || exit 1
sha256sum ./*.deb
sudo dpkg -i ./unity-settings-daemon_*.deb ./libunity-settings-daemon1_*.deb ./unity-settings-daemon-schemas_*.deb > ~/p1/usd-dpkg.log 2>&1; echo "dpkg rc=$?"
sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=300 install -y -q ibus-m17n > ~/p1/m17n.log 2>&1; echo "ibus-m17n rc=$?"
dpkg-query -W unity-settings-daemon libunity-settings-daemon1 unity-settings-daemon-schemas unity unity-session ibus ibus-m17n im-config
