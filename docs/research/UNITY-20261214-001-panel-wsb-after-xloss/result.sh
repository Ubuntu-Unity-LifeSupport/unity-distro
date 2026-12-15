#!/bin/bash
# result.sh TAG - UNITY-20261214-001 on target2 (sudo), after a logout: wait for the capture to end, then summarise:
# how long the scope lived after the Logout, whether jobs were seen, the hung facts if any, and the user journal from
# 10 s before the Logout to the end of the capture.
set -u
TAG=$1
C=/var/log/t001/cap-$TAG.txt
for i in $(seq 120); do grep -q '^== capture end' "$C" 2>/dev/null && break; sleep 1; done
t0=$(sed -n 's/.*start .* uptime \([0-9.]*\)$/\1/p' "$C" | head -1)
gone=$(awk '/scope_procs=gone/ {sub("t=","",$2); print $2; exit}' "$C")
end=$(sed -n 's/^== scope gone and no jobs at t=//p' "$C")
hung=$(grep -c '^== HUNG' "$C")
if [ -n "$gone" ]; then d=$(echo "$gone - $t0 - 1" | bc); else d=">89"; fi
if [ -n "$end" ]; then j=$(echo "$end - $t0 - 1" | bc); else j=">89"; fi
verdict=closed; [ "$j" = ">89" ] && verdict=hung || { [ "$(echo "$j >= 30" | bc)" = 1 ] && verdict=hung || { [ "$(echo "$j >= 10" | bc)" = 1 ] && verdict=slow; }; }
echo "== result $TAG: scope gone ${d} s, user jobs empty ${j} s after Logout, hung-facts $hung -> $verdict" | tee -a /var/log/t001/summary.txt
grep -E '^   job: ' "$C" | sort | uniq -c | sort -rn | head -8 | sed 's/^/   seen /'
grep -A60 '^== HUNG' "$C" | head -60
journalctl -b -o short-monotonic --no-pager _UID=1000 | awk -v a="$t0" '{if (match($0, /^\[ *[0-9.]+\]/)) {t=substr($0, 2, RLENGTH-2)+0; if (t >= a-10 && t <= a+95) print}}' > /var/log/t001/journal-$TAG.txt
echo "   journal lines: $(wc -l < /var/log/t001/journal-$TAG.txt)"
