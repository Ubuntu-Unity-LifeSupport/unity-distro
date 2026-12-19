#!/bin/sh
# make-chroot.sh ROOT - UNITY-20261214-004: a resolute dev chroot with notify-osd's build-deps, for compiling the
# patched tree and a startup smoke test (xvfb, dbus, libnotify-bin). Not a package build: the package is built with
# sbuild. Run on builder; ROOT under /srv/build/B-1214-004.
set -e
ROOT=$1
mkdir -p /srv/build/B-1214-004/tmp
TMPDIR=/srv/build/B-1214-004/tmp mmdebstrap --mode=unshare --variant=buildd --components="main universe" \
  --include=autopoint,gettext,gnome-common,intltool,libdbus-1-dev,libdbus-glib-1-dev,libglib2.0-dev,libgtk-3-dev,libnotify-dev,libwnck-3-dev,xvfb,xauth,dbus,dbus-x11,libnotify-bin,autoconf,automake,libtool,pkgconf \
  resolute "$ROOT" http://de.archive.ubuntu.com/ubuntu
