#!/bin/bash
# fetchcount.sh - UNITY-20261214-002, DC condition 4 (doubled engine fetches), on target2 (as mike over ssh, sudo):
# checks that the installed libkeyboard.so is the build's (build-id), runs i1/fetch.bt (bpftrace, -B line, no -p)
# around two rounds of func.sh restart (kill ibus-daemon, `ibus-daemon -drx`), and prints every traced call and the
# count per round. One clear_ibus and one fetch_ibus_engines (+ its result) per restart is the expected pattern; a count
# that grows from round to round would be the doubled handlers the DC warned about.
set -u
L=/usr/lib/x86_64-linux-gnu/unity-settings-daemon-1.0/libkeyboard.so
echo "== fetchcount $(date -u +%FT%TZ); u-s-d $(dpkg-query -W -f='${Version}' unity-settings-daemon); libkeyboard.so sha256 $(sha256sum $L | cut -c1-16), dbgsym $(dpkg-query -W -f='${Version}' unity-settings-daemon-dbgsym)"
sudo timeout 120 bpftrace -B line /home/mike/p1/fetch.bt > /tmp/fetch.out 2>&1 & sleep 8
for r in 1 2; do
  n0=$(wc -l < /tmp/fetch.out)
  bash /home/mike/p1/func.sh restart | grep -E 'engine|CRITICAL|after kill|started'
  sleep 3
  echo "   round $r calls:"; tail -n +$((n0 + 1)) /tmp/fetch.out | sed 's/^/     /'
  echo "RESULT round $r: clear_ibus $(tail -n +$((n0 + 1)) /tmp/fetch.out | grep -c ' clear_ibus'), fetch_ibus_engines $(tail -n +$((n0 + 1)) /tmp/fetch.out | grep -c ' fetch_ibus_engines pid'), fetch_ibus_engines_result $(tail -n +$((n0 + 1)) /tmp/fetch.out | grep -c fetch_ibus_engines_result)"
done
wait
head -1 /tmp/fetch.out
