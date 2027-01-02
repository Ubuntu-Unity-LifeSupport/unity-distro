#!/bin/bash
# esc.sh - target: Esc during a press of 3 s on the icon of System Settings, let go on the spot: nothing must start; then a short press
cd ~/p4; export LC_ALL=C.UTF-8 XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu; for i in 1 2 3; do (echo 2020 | sudo -S -p "" python3 press.py 32 357 3000 &) ; sleep 3.2; bash s.sh python3 kb.py key esc; sleep 4; echo "$i Esc while held: started $(ps -C unity-control-center -o pid= | wc -l)"; done
echo 2020 | sudo -S -p "" python3 press.py 32 357 80; sleep 3; echo "short press after it: started $(ps -C unity-control-center -o pid= | wc -l)"; ps -C unity-control-center -o pid= | xargs -r kill
