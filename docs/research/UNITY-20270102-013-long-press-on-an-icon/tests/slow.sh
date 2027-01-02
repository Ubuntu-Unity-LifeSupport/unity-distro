#!/bin/bash
# slow.sh table|tremble|away|drag|key - target: rows of UNITY-20270102-013, icon of System Settings at 32,357
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8 XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu; K() { bash s.sh python3 kb.py key "$@"; }
up() { s=0; for k in $(seq 20); do ps -C unity-control-center -o pid= > /dev/null && { s=1; break; }; sleep .2; done; sleep 1.5; ps -C unity-control-center -o pid= | xargs -r kill; sleep 1.5; }
fav() { bash s.sh gsettings get com.canonical.Unity.Launcher favorites; }
echo "== $1 $(date -u +%FT%TZ) plugin $(sha256sum < /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8)"
case $1 in
table) bash hold.sh 10 80 230 260 400 1000 | tail -5;;
tremble) a=$(fav); n=0; for i in $(seq 10); do S python3 press.py 32 357 400 3,-4 -4,5 5,-3 -3,4 2,-5 -2,3; up; n=$((n+s)); done; echo "400 ms, trembling by 3 to 5 points: started $n of 10"
  n=0; for i in $(seq 10); do S python3 press.py 32 333 400 0,-5 0,-3 0,-5 0,-2; up; n=$((n+s)); done; echo "the same at the upper edge of the icon, partly over its neighbour: started $n of 10"; [ "$a" = "$(fav)" ] && echo "favourites unchanged" || fav;;
away) a=$(fav); n=0; for i in $(seq 5); do S python3 press.py 32 357 900 0,10 0,20 0,30 0,15 0,0; up; n=$((n+s)); done; echo "30 points away and back: started $n of 5"; n=0; for i in $(seq 5); do S python3 press.py 32 357 900 40,0 90,0 40,0 0,0; up; n=$((n+s)); done; echo "90 points to the side and back: started $n of 5"; [ "$a" = "$(fav)" ] && echo "favourites unchanged" || fav; S python3 press.py 32 357 80; up; echo "a short press straight after it: started $s of 1";;
key) S python3 press.py 32 357 500; sleep 4; K type:zvuk sleep:1;;
esac
