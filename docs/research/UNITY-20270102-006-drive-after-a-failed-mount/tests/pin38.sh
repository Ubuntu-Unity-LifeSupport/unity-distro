#!/bin/bash
# pin38.sh look|cancel|type|drag X Y Y2|give|order - target: a cancelled password, a program pinned by dragging it from the Dash beside the drive, the right password
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; K() { bash s.sh python3 kb.py key "$@"; }
fav() { bash s.sh gsettings get com.canonical.Unity.Launcher favorites; }
echo "== $* $(date -u +%T)"
case $1 in
cancel) fav > fav.before; cat fav.before; S python3 mouse.py 32 416; sleep 3; K esc; sleep 2;;
type) S python3 mouse.py 32 62; sleep 2; K type:"$2" sleep:3;;
drag) S python3 press.py "$2" "$3" 2500 20,0 60,0 $((32-$2+60)),$(($4-$3)) $((32-$2)),$(($4-$3)) $((32-$2+1)),$(($4-$3+1)) $((32-$2)),$(($4-$3)) $((32-$2)),$(($4-$3)); sleep 3; fav;;
give) S python3 mouse.py 32 "$2"; sleep 3; K type:p9test enter; sleep 8; echo "windows of the drive: $(bash s.sh python3 kb.py wins | grep -c P9SECRET)"; fav;;
order) fav;;
esac
