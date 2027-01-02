#!/bin/bash
# press11.sh N - target: N presses of 80 ms on the icon of the drive with a password (32,416), Esc, 2 s; the X server's time between press and release; a lost press is one without a question
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8; K() { bash s.sh python3 kb.py key "$@"; }
q() { for x in $(bash s.sh xprop -root _NET_CLIENT_LIST | grep -o "0x[0-9a-f]*"); do bash s.sh xprop -id $x WM_CLASS; done | grep -ci '"compiz"'; }
echo "$(date -u +%FT%TZ) plugin $(sha256sum < /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8)"; bash s.sh stdbuf -oL xinput test-xi2 --root > hold-xi.txt 2>&1 & sleep 1
ok=0; r=""; for i in $(seq $1); do l=$(wc -l < hold-xi.txt); S python3 hold.py 32 416 80; sleep 3; a=$(q); d=$(tail -n +$((l+1)) hold-xi.txt | awk '/^EVENT type 15 /{a=1} /^EVENT type 16 /{a=2} /time:/{if(a==1)p=$2; if(a==2)q=$2; a=0} END{print q-p}'); [ $a = 1 ] && ok=$((ok+1)); r="$r $d$([ $a = 0 ] && echo LOST)"; K esc; sleep 2; done
echo "$(date -u +%T) asked $ok of $1; X times:$r"; ps -C xinput -o pid= | xargs -r kill
