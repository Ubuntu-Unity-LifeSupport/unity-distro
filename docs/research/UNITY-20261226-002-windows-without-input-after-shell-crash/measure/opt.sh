#!/bin/bash
# opt.sh TAG - test machine: two cases of c3.py with the option show-minimized-windows off, put back afterwards
P=org.compiz.unityshell:/org/compiz/profiles/unity/plugins/unityshell/; cd ~/p4
gsettings get $P show-minimized-windows; gsettings set $P show-minimized-windows false; sleep 2; python3 c3.py $1 2S 2M; gsettings reset $P show-minimized-windows; gsettings get $P show-minimized-windows
