#!/bin/bash
# boot-wait.sh STEP - wait until target2 answers ssh and its session manager is at least 62 s old, then run m3.sh STEP
for i in $(seq 60); do ssh -o ConnectTimeout=4 target2 true 2>/dev/null && break; sleep 5; done
e=0
for i in $(seq 40); do
  e=$(ssh target2 'ps -o etimes= -C cinnamon-sessio | head -1' 2>/dev/null | tr -d ' ')
  [ -n "$e" ] && [ "$e" -ge 62 ] && break
  sleep 5
done
echo "  (session manager age ${e} s)"
[ -n "$e" ] || { echo "  NO SESSION MANAGER - step not run"; exit 1; }
[ $# -gt 0 ] && ssh target2 "~/p1/m3.sh $*"
