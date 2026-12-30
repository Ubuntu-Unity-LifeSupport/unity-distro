#!/bin/bash
# page.sh - target: the page inside the session
export XDG_RUNTIME_DIR=/run/user/1000; for q in $(ps -C unity-control-center -o pid=); do kill $q; done; sleep 1
systemd-run --user --collect --quiet unity-control-center startup; sleep 5; journalctl --user --since "-6s" -o cat --no-pager | grep -i "control-center\|critical\|warning" | tail -5
