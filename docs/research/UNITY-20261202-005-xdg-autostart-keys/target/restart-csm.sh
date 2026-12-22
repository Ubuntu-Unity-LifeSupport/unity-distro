#!/bin/bash
# restart-csm.sh - UNITY-20261202-005 on target as mike: crash unity-indicator-appearance's oldest process (the one
# cinnamon-session started) and see whether cinnamon-session starts it again (X-GNOME-AutoRestart=true).
set -u
list() { local p; for p in $(pgrep -u mike -f '[u]nity-indicator-appearance'); do grep -q unity-indicator-appearance /proc/$p/cmdline 2>/dev/null && echo "$p:$(awk '{print $4}' /proc/$p/stat):$(sed 's#.*/##' /proc/$p/cgroup)"; done; }
echo "before: $(list | tr '\n' ' ')"
main=$(pgrep -u mike -o -f '[u]nity-indicator-appearance')
echo "SIGSEGV to $main (parent $(awk '{print $4}' /proc/$main/stat))"
kill -SEGV $main; sleep 8
echo "after 8 s: $(list | tr '\n' ' ')"
