#!/bin/bash
# cb-analyse.sh JOURNAL_DIR TAG... - UNITY-20261214-001 package tests, on builder: per CB boot, from the saved user
# journal (journal-boot-TAG.txt) and capture (cap-TAG.txt): how the boot session's unity7 ended after the lightdm
# restart and whether it was restarted; units restarted after exit 1; stop-sigterm timeouts; the three longest user
# unit stops after the measured Logout ("Stopping X" -> "Stopped X"); and when the next session's unity7 started,
# counted from the Logout.
set -u
D=$1; shift
for T in "$@"; do
  J=$D/journal-${JPREFIX:-boot}-$T.txt; C=$D/cap-$T.txt
  t0=$(sed -n 's/.*start .* uptime \([0-9.]*\)$/\1/p' "$C" | head -1)
  echo "== $T (Logout at uptime $t0)"
  echo "   unity7 ends: $(grep 'unity7.service: Main process exited' "$J" | sed -E 's/^\[ *([0-9.]+)\].*exited, /\1 /' | tr '\n' ';')"
  echo "   unity7 Scheduled restart: $(grep -c 'unity7.service: Scheduled restart' "$J"); stop-sigterm timeouts: $(grep -c 'stop-sigterm. timed out' "$J")"
  echo "   restarted after exit (unit: count): $(grep -o -E '[^ ]+\.service: Scheduled restart' "$J" | sed 's/: Sch.*//' | sort | uniq -c | awk '{printf "%s %s; ", $2, $1}')"
  awk -v a="$t0" '
    match($0, /^\[ *[0-9.]+\]/) { t = substr($0, 2, RLENGTH-2) + 0; if (t < a) next
      if (match($0, /Stopping [^ ]+\.service/)) { u = substr($0, RSTART+9, RLENGTH-9); if (!(u in s)) s[u] = t }
      if (match($0, /Stopped [^ ]+\.service/)) { u = substr($0, RSTART+8, RLENGTH-8); if ((u in s) && !(u in e)) e[u] = t }
      if (!nu && $0 ~ /Started unity7.service/) { nu = t } }
    END { for (u in e) printf "%.2f %s\n", e[u]-s[u], u; printf "NEXT %.2f\n", (nu ? nu - a : -1) }' "$J" > /tmp/cb-an.$$
  echo "   longest stops (s unit): $(grep -v '^NEXT' /tmp/cb-an.$$ | sort -rn | head -3 | tr '\n' ';')"
  echo "   next session's unity7 started $(sed -n 's/^NEXT //p' /tmp/cb-an.$$) s after the Logout"
  rm -f /tmp/cb-an.$$
done
