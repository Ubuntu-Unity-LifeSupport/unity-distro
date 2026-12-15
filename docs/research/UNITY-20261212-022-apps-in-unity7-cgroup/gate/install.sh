#!/bin/bash
# install.sh - UNITY-20261212-022 gated-build checks on target2 (as mike over ssh), after setup.sh on Clean-2 (live
# archive and stack, now with unity +unity20 and unity-session +unity6): installs the gate build's unity debs from
# ~/p1/gate with dpkg -i and prints their sha256 and the installed versions.
set -u
cd ~/p1/gate || exit 1
sha256sum ./*.deb
sudo dpkg -i ./unity_*.deb ./libunity-core-6.0-9_*.deb ./unity-services_*.deb ./unity-schemas_*.deb ./unity-uwidgets_*.deb > ~/p1/gate-dpkg.log 2>&1; echo "dpkg rc=$?"
dpkg-query -W unity libunity-core-6.0-9 unity-services unity-schemas unity-uwidgets unity-session
