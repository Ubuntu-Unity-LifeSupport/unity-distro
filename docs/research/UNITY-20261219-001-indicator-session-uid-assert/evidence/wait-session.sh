#!/bin/bash
# Wait (max 240 s) until target answers ssh and mike's graphical session runs indicator-session-service and a
# logind seat0 session of class user exists, then let it settle 60 s so the AccountsUser proxies exist.
end=$((SECONDS + 240))
while [ $SECONDS -lt $end ]; do
  if timeout 8 ssh -o ConnectTimeout=5 target 'ps -C indicator-sessi -o pid= >/dev/null && loginctl list-sessions --no-legend | grep -q "seat0 .* user "' 2>/dev/null; then
    echo "session up after ${SECONDS}s"; sleep 60; echo settled; exit 0
  fi
  sleep 5
done
echo "TIMEOUT"; exit 1
