#!/bin/bash
# cancel.sh - target: the password dialog cancelled (Esc), then the drive's icon pressed again 3 s and 40 s later; is the dialog there (a window of compiz on the list)
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; S() { echo 2020 | sudo -S -p "" "$@"; }
dlg() { k=0; for x in $(bash s.sh xprop -root _NET_CLIENT_LIST | grep -o "0x[0-9a-f]*"); do bash s.sh xprop -id $x WM_CLASS | grep -qi compiz && k=$((k+1)); done; echo $k; }
echo "dialogs now $(dlg)"; bash s.sh python3 kb.py key esc; sleep 3; echo "$(date -u +%T) cancelled, 3 s: dialogs $(dlg)"
S python3 mouse.py 32 416; sleep 3; echo "$(date -u +%T) pressed: dialogs $(dlg)"; sleep 34; S python3 mouse.py 32 416; sleep 3; echo "$(date -u +%T) pressed 40 s after the first: dialogs $(dlg)"
