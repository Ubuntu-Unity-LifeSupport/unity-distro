#!/bin/bash
# cmp.sh OLD.deb NEW.deb DIR - both packages unpacked side by side (DIR must be new): files, modes, content, control, scripts
mkdir "$3" && mkdir "$3/old" "$3/new" "$3/oc" "$3/nc" || exit 1
dpkg-deb -x "$1" "$3/old"; dpkg-deb -x "$2" "$3/new"; dpkg-deb -e "$1" "$3/oc"; dpkg-deb -e "$2" "$3/nc"
echo "== modes and names"; diff <(cd "$3/old" && find . -printf '%M %p\n' | sort -k2) <(cd "$3/new" && find . -printf '%M %p\n' | sort -k2) && echo same
echo "== content"; diff -r -q "$3/old" "$3/new"; diff -r -u "$3/old/etc" "$3/new/etc" 2>/dev/null; diff -r -u "$3/old/usr/bin" "$3/new/usr/bin"; diff -r -u "$3/old/usr/lib" "$3/new/usr/lib" 2>/dev/null
echo "== control"; diff -r -u -x md5sums "$3/oc" "$3/nc"
