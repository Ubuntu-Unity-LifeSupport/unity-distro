#!/bin/sh
# verifier build: build.sh TREE (inside chroot, e.g. /verifier/stock)
cd "$1" || exit 1
NOCONFIGURE=1 ./autogen.sh > autogen.log 2>&1; echo "autogen rc=$?"
./configure --prefix=/usr > configure.log 2>&1; echo "configure rc=$?"
make -C src -j4 > make-src.log 2>&1; echo "make src rc=$?"
ls -l src/notify-osd; sha256sum src/notify-osd
