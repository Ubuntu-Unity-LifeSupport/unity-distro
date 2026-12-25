#!/bin/sh
# make-chroot.sh SRC ROOT - UNITY-20261225-004 (the harness of UNITY-20261224-004): resolute chroot with Unity's build-deps (our nux and other packages from
# the live archive) and Xorg with the dummy driver for the nux tests (as UNITY-20261215-004's ut/). Run on builder.
# SRC: a pristine `git archive` of the unity repo at the code commit (the tested tree is checked file by file
# against it). ROOT: under /srv/build/A-1225-004.
set -e
SRC=$1 ROOT=$2
TMPDIR=/srv/build/A-1225-004/tmp mmdebstrap --mode=unshare --variant=buildd --components="main universe" \
  --include=xvfb,xauth,dbus,dbus-x11,patch,cmake \
  --customize-hook="copy-in $SRC /" \
  --customize-hook="upload /srv/aptly/public/unity-distro-archive.asc /etc/apt/keyrings/unity-distro.asc" \
  --customize-hook='echo "deb [signed-by=/etc/apt/keyrings/unity-distro.asc] http://192.168.56.10:8080 resolute main" > "$1/etc/apt/sources.list.d/unity-distro.list"' \
  --customize-hook='chroot "$1" apt-get update' \
  --customize-hook='chroot "$1" apt-get -y build-dep /src' \
  --customize-hook='chroot "$1" apt-get -y install xserver-xorg-core xserver-xorg-video-dummy x11-utils libgl1-mesa-dri' \
  resolute "$ROOT" http://de.archive.ubuntu.com/ubuntu
