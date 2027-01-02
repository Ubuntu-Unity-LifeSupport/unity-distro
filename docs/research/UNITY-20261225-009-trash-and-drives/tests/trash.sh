#!/bin/bash
# trash.sh TAG N CLOSE - target, session of mike (UNITY-20261225-009): N presses of Super+T; after each, up to 10 s for a window of the file manager that shows the trash; then it is closed (alt+F4) and CLOSE s are waited
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8
wins() { python3 kb.py wins | sed 's/^..//'; }
ok=0
for i in $(seq 1 "$2"); do
  b=$(wins | grep -c "Корзина\|Trash"); t=$(date +%s.%N); python3 kb.py key super+t
  for w in $(seq 1 50); do n=$(wins | grep -c "Корзина\|Trash"); [ "$n" -gt "$b" ] && break; sleep 0.2; done
  e=$(python3 -c "print('%.1f' % ($(date +%s.%N) - $t))"); [ "$n" -gt "$b" ] && { r="opened after $e s"; ok=$((ok + 1)); } || r="NOTHING in $e s"
  a=$(python3 kb.py wins | grep '^\*'); echo "$(date -u +%T) $1 $i: before $b, $r; in front $a"
  [ "$n" -gt "$b" ] && { python3 kb.py key alt+f4; sleep 0.5; wins | grep -q "Корзина\|Trash" && echo "      still open"; }
  sleep "$3"
done
echo "$1: $ok of $2"
