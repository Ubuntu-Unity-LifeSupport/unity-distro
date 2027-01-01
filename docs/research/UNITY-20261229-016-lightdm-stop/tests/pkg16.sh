#!/bin/bash
# pkg16.sh install|log|published - target, as mike over ssh: the built package of UNITY-20261229-016
export LC_ALL=C DEBIAN_FRONTEND=noninteractive
S() { echo 2020 | sudo -S -p "" "$@"; }
V=1.32.0-6ubuntu4+unity5
D="$HOME/p4/lightdm_${V}_amd64.deb $HOME/p4/liblightdm-gobject-1-0_${V}_amd64.deb"
prog() { q=$(systemctl show lightdm -p MainPID --value); want=$(dpkg-deb --fsys-tarfile ~/p4/lightdm_${V}_amd64.deb | tar -xO ./usr/sbin/lightdm | sha256sum | cut -c1-64); have=$(S sha256sum "/proc/$q/exe" | cut -c1-64)
  [ "$want" = "$have" ] && echo "the running LightDM is the one in the package" || { echo "ANOTHER LIGHTDM RUNS"; return 1; }; }
case $1 in
install) sha256sum $D | sed "s|$HOME/p4/||"; S apt-get install -y --no-remove $D 2>&1 | grep "Setting up\|^E\|remov"; dpkg --verify lightdm liblightdm-gobject-1-0 && echo "verify clean"
  S systemctl restart lightdm; sleep 45; prog ;;
prog) prog ;;
log) S cat /var/log/lightdm/lightdm.log ;;
published) S apt-get install -y --allow-downgrades --no-remove lightdm=1.32.0-6ubuntu4+unity4 liblightdm-gobject-1-0=1.32.0-6ubuntu4+unity4 2>&1 | grep "Setting up\|^E\|remov"; S systemctl restart lightdm; sleep 45; dpkg-query -W lightdm ;;
esac
