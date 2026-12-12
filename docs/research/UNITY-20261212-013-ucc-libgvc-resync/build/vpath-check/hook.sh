cp -a "$1" /tmp/vsrc && cd /tmp/vsrc && NOCONFIGURE=1 ./autogen.sh --disable-onlineaccounts > /tmp/ag.log 2>&1; echo "VPATH autogen rc=$?"
mkdir -p /tmp/vb && cd /tmp/vb && /tmp/vsrc/configure --disable-onlineaccounts --disable-updatemimedb > /tmp/cf.log 2>&1; echo "VPATH configure rc=$? (srcdir /tmp/vsrc, builddir /tmp/vb)"
make -C shell > /tmp/mk-shell.log 2>&1; echo "VPATH make -C shell rc=$?"; tail -3 /tmp/mk-shell.log
make -C panels/sound > /tmp/mk.log 2>&1; rc=$?; grep -n "mkenums\|gvc-enum-types\|error" /tmp/mk.log | head -20; tail -5 /tmp/mk.log; echo "VPATH make -C panels/sound rc=$rc"
echo "VPATH generated in builddir:"; ls -l /tmp/vb/panels/sound/.libs/libgnomevolumecontrol.a /tmp/vb/panels/sound/gvc-enum-types.c /tmp/vb/panels/sound/gvc-enum-types.h /tmp/vb/panels/sound/.libs/libsound.so 2>&1
echo "VPATH generated in srcdir (expect none):"; ls /tmp/vsrc/panels/sound/ | grep -c gvc-enum-types
exit 1
