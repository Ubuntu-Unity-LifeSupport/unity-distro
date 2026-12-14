#!/bin/bash
# series-boot.sh TAG N LOG - on builder after a cold start of target2: run cold-check.sh for boot N, append its record
# to LOG, print a one-line summary, then power the guest off over ssh (the next cold cycle is driven from the session).
set -u
C=$(dirname "$(readlink -f "$0")")
timeout 590 bash "$C/cold-check.sh" "$1" "$2" >> "$3" 2>&1
R=$(sed -n "/== $1 boot $2:/,\$p" "$3")
echo "$1 boot $2: $(echo "$R" | grep -o 'NRestarts=[0-9]*' | head -1), segfaults $(echo "$R" | grep -c 'segfault'), frame-023 $(echo "$R" | grep -c 'libgtk-3.so.0.2420.32\[141aea'), watcher $(echo "$R" | sed -n 's/.*watcher of compiz: //p' | head -1)$(echo "$R" | grep -q 'did not settle' && echo ', DID NOT SETTLE')"
ssh -o ConnectTimeout=5 target2 'sudo systemctl poweroff' > /dev/null 2>&1
