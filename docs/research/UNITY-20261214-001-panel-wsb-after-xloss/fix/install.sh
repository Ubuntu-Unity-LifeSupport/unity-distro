#!/bin/bash
# install.sh - UNITY-20261214-001 fix tests on target2 (as mike over ssh), after setup.sh on Clean-2: installs the built
# unity-session 49.4+unity7 from ~/p1/fix with dpkg -i, prints its sha256 and version, and the property check (DC test
# 6): RestartPreventExitStatus, Restart and drop-ins of every covered unit, loaded from the user manager after a
# daemon-reload.
set -u
cd ~/p1/fix || exit 1
sha256sum ./unity-session_*_all.deb
sudo dpkg -i ./unity-session_*_all.deb > ~/p1/fix-dpkg.log 2>&1; echo "dpkg rc=$?"
dpkg-query -W unity-session unity unity-settings-daemon bamfdaemon indicator-keyboard
systemctl --user daemon-reload
for u in bamfdaemon unity-panel-service unity-settings-daemon indicator-keyboard unity7 \
         'app-a11y\x2dprofile\x2dmanager\x2dindicator\x2dautostart@autostart' 'app-nemo\x2dunity\x2dautostart@autostart' \
         'app-onboard\x2dautostart@autostart' 'app-unity\x2dindicator\x2dappearance@autostart'; do
  echo "   $u: $(systemctl --user show -p Restart -p RestartPreventExitStatus -p TimeoutStopUSec "$u.service" | tr '\n' ' ')"
done
