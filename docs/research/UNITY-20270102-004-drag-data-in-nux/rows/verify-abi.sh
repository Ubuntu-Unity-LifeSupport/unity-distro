#!/bin/bash
# verify-abi.sh DEBDIR - builder: exported symbols and installed headers of the new nux against the published +unity3
set -e; D=$1; T=$(mktemp -d /srv/build/B-0102-004/abi.XXXX); N=/srv/aptly/public/pool/main/n/nux; O=4.0.8+18.10.20180623-0ubuntu15+unity3; W=4.0.8+18.10.20180623-0ubuntu15+unity4
for p in libnux-4.0-0 libnux-4.0-dev; do dpkg-deb -x $N/${p}_${O}_amd64.deb $T/old; dpkg-deb -x $D/${p}_${W}_amd64.deb $T/new; done
for l in libnux-4.0 libnux-core-4.0 libnux-graphics-4.0; do for s in old new; do nm -D --defined-only $T/$s/usr/lib/x86_64-linux-gnu/$l.so.0 | awk '{print $2,$3}' | sort > $T/$s.$l; done; echo "$l: $(wc -l < $T/old.$l) symbols before, $(wc -l < $T/new.$l) after, different: $(diff $T/old.$l $T/new.$l | grep -c '^[<>]' || true)"; diff $T/old.$l $T/new.$l || true; done
diff -r $T/old/usr/include $T/new/usr/include && echo "headers the same"
for p in libnux-4.0-0; do diff <(dpkg-deb -f $N/${p}_${O}_amd64.deb Depends) <(dpkg-deb -f $D/${p}_${W}_amd64.deb Depends) && echo "$p: same dependencies"; done; echo "$T"
