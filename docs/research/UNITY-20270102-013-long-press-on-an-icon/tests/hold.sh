#!/bin/bash
# hold.sh N MS... - target, published unity: N ordinary presses on the icon of System Settings (32,357) for each holding time; does the program start within 4 s; the time between press and release as the X server has it
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8 XDG_CURRENT_DESKTOP=Unity:Unity7:ubuntu; N=$1; shift
sed 's/^x, y = .*/x, y = int(sys.argv[1]), int(sys.argv[2]); W, H = 1280, 800; HOLD = int(sys.argv[3]) \/ 1000/; s/ev((1, 272, 1)); ev((1, 272, 0))/os.write(fd, struct.pack("llHHi", 0, 0, 1, 272, 1) + struct.pack("llHHi", 0, 0, 0, 0, 0)); time.sleep(HOLD); ev((1, 272, 0))/' mouse.py > hold.py
echo "$(date -u +%FT%TZ) $(dpkg-query -W -f '${Version}' unity | sed 's/.*+/+/') plugin $(sha256sum < /usr/lib/x86_64-linux-gnu/compiz/libunityshell.so | cut -c1-8)"
bash s.sh stdbuf -oL xinput test-xi2 --root > hold-xi.txt 2>&1 & sleep 1
for ms in "$@"; do ok=0; r=""; for i in $(seq $N); do l=$(wc -l < hold-xi.txt); S python3 hold.py 32 357 $ms; s=0; for k in $(seq 20); do ps -C unity-control-center -o pid= > /dev/null && { s=1; break; }; sleep .2; done
 d=$(tail -n +$((l+1)) hold-xi.txt | awk '/^EVENT type 15 /{a=1} /^EVENT type 16 /{a=2} /time:/{if(a==1)p=$2; if(a==2)q=$2; a=0} END{print q-p}')
 ok=$((ok+s)); r="$r $d$([ $s = 0 ] && echo LOST)"; sleep 1.5; ps -C unity-control-center -o pid= | xargs -r kill; sleep 1.5; done; echo "$(date -u +%T) held $ms ms: started $ok of $N; X times:$r"; done
ps -C xinput -o pid= | xargs -r kill
