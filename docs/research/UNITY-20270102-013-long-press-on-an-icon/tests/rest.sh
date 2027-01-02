#!/bin/bash
# rest.sh key|move|trash|wins MS|end - target: rest of the rows of UNITY-20270102-013
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8 XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu; K() { bash s.sh python3 kb.py key "$@"; }
fav() { bash s.sh gsettings get com.canonical.Unity.Launcher favorites; }; names() { fav | tr -d "'[]" | sed 's/application:\/\///g; s/unity:\/\///g; s/\.desktop//g'; }
echo "== $* $(date -u +%T) plugin $(sha256sum < /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8)"
case $1 in
key) S python3 press.py 32 357 500; sleep 4; K type:zvuk sleep:1;;
move) fav > fav.before; names; S python3 press.py 32 298 2700 0,0 0,0 0,0 0,-20 0,-50 0,-80 0,-118 0,-118 0,-118; sleep 2; names;;
trash) S python3 press.py 32 298 3000 0,0 0,0 0,0 0,15 0,50 0,200 0,400 0,470 0,470 0,470; sleep 2; names;;
restore) bash s.sh gsettings set com.canonical.Unity.Launcher favorites "$(cat fav.before)"; sleep 2; names;;
wins) ps -C pluma -o pid= | xargs -r kill; sleep 1; (bash s.sh pluma --new-window > /dev/null 2>&1 &); sleep 4; (bash s.sh pluma --new-window > /dev/null 2>&1 &); sleep 3; (bash s.sh unity-control-center > /dev/null 2>&1 &); sleep 4; echo "active before: $(bash s.sh xprop -root _NET_ACTIVE_WINDOW | grep -o '0x[0-9a-f]*' | xargs -I{} bash s.sh xprop -id {} WM_CLASS)"
  S python3 press.py 32 416 "$2"; sleep 2; echo "after the press of $2 ms: $(bash s.sh xprop -root _NET_ACTIVE_WINDOW | grep -o '0x[0-9a-f]*' | xargs -I{} bash s.sh xprop -id {} WM_CLASS)"; S python3 press.py 32 416 "$2"; sleep 2;;
end) K esc; ps -C pluma,unity-control-center -o pid= | xargs -r kill;;
esac
