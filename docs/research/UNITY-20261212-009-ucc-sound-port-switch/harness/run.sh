#!/bin/bash
# UNITY-20261212-009: build and run sanchox's harness and the DC cases against ef8324f and pr1 (on target-desktop)
H=$HOME/h009
PKGS="glib-2.0 gobject-2.0 gio-2.0 libpulse libpulse-mainloop-glib"
GVC="gvc-mixer-card.c gvc-mixer-stream.c gvc-channel-map.c gvc-mixer-ui-device.c gvc-mixer-sink.c gvc-mixer-source.c gvc-mixer-sink-input.c gvc-mixer-source-output.c gvc-mixer-event-role.c"
date -u; gcc --version | head -1; pkg-config --modversion libpulse glib-2.0
for tree in ${TREES:-base pr1}; do
  SRC=$H/$tree/panels/sound
  for test in test-port-switch dc-tests; do
    T=$H/harness/panels/sound/test-port-switch/test-port-switch.c; [ $test = dc-tests ] && T=$H/harness/dc-tests.c
    OUT=$H/out-$tree-$test; mkdir -p "$OUT"
    for f in $GVC; do gcc -c -g -O1 -w -DG_LOG_DOMAIN=\"sound-cc-panel\" -I$H/cfg -I"$SRC" $(pkg-config --cflags $PKGS) "$SRC/$f" -o "$OUT/${f%.c}.o"; done
    gcc -g -O1 -w -DG_LOG_DOMAIN=\"sound-cc-panel\" -I$H/cfg -I"$SRC" $(pkg-config --cflags $PKGS) "$T" "$OUT"/*.o $(pkg-config --libs $PKGS) -lm -o "$OUT/t"
    echo "===== $tree / $test"
    env -u LD_PRELOAD "$OUT/t" -k 2>&1 | grep -E "^(ok|not ok)|Bail|ERROR|CRITICAL" | cut -c1-200
    echo "exit ${PIPESTATUS[0]}"
  done
done
