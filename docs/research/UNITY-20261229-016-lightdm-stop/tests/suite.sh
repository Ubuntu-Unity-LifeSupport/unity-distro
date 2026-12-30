#!/bin/bash
# suite.sh REV... - builder: LightDM's own test suite in the test root, on the unpacked source /w/ldm-REV with all patches; without Qt and introspection
# "make check" runs the tests one by one; a test that fails in both revisions is not of the patch
# Before it, in the root, once for each REV: a user with number 1000, a directory /w/ldm-REV/b of that user, and in tests/data/system.conf and session.conf
#   <listen>unix:tmpdir=/tmp</listen> changed to <listen>unix:dir=/w/ldm-REV/b</listen> (the suite redirects /tmp, a new dbus-daemon puts its socket there)
O=/home/claude/work/a/1229-016
for r in "$@"; do
  test -e ~/coordinator/PAUSE && { echo PAUSE; exit 1; }
  /srv/build/A-1226-004/ut/enter2.sh bash -c "cd /w/ldm-$r && export QUILT_PATCHES=debian/patches && { test -e .pc/applied-patches || quilt push -a; } && autoreconf -fi && ./configure --prefix=/usr --sysconfdir=/etc --localstatedir=/var --with-greeter-user=lightdm --disable-liblightdm-qt5 --disable-liblightdm-qt --disable-introspection --disable-gtk-doc --disable-vala && make -j3 && dbus-uuidgen --ensure && chown -R 1000:1000 /w/ldm-$r && setpriv --reuid 1000 --regid 1000 --clear-groups env HOME=/tmp make -k check" > "$O/suite-$r.log" 2>&1
  echo "$r: rc $?, $(grep -a -E '^# (TOTAL|PASS|SKIP|FAIL|ERROR):' "$O/suite-$r.log" | tr -d '#' | xargs) ($(date -u +%T))"
done
