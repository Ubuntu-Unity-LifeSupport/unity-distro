#!/bin/bash
# guest-off.sh - end target2's leftover test clients (inhibit-hold.py, xsmp-*) by exact PID, then power the guest off
ssh target2 'for p in $(ps -eo pid=,args= | awk "/[i]nhibit-hold.py|[x]smp-slow|[x]smp-late-end/ {print \$1}"); do echo "  ending test client $p"; kill "$p"; done; sleep 1; sudo systemctl poweroff'
echo "  poweroff rc=$?"
