#!/bin/sh
# mkchroot.sh - UNITY-20261220-002 unit-test chroot (as UNITY-20261220-004's): resolute + unity's build-deps, /src copied in
B=/srv/build/B-1220-002
sudo mmdebstrap --components=main,universe \
  --customize-hook="copy-in $B/src /" \
  --customize-hook='upload /srv/aptly/public/unity-distro-archive.asc /etc/apt/keyrings/unity-distro.asc' \
  --customize-hook='sh -c "echo \"deb [signed-by=/etc/apt/keyrings/unity-distro.asc] http://192.168.56.10:8080 resolute main\" > \"$1/etc/apt/sources.list.d/unity-distro.list\""' \
  --customize-hook='chroot "$1" apt-get update' \
  --customize-hook='chroot "$1" apt-get -y build-dep /src' \
  --include=build-essential,cmake \
  resolute $B/ut http://de.archive.ubuntu.com/ubuntu > $B/make-chroot.log 2>&1
echo "mmdebstrap rc=$?" >> $B/make-chroot.log
