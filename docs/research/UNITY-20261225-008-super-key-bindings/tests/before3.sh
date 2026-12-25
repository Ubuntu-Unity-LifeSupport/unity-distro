#!/bin/bash
# before3.sh PREFIX - builder: row 14 (CapsLock on, NumLock on) and row 15 (lock and unlock).
cd /home/claude/work/a/1225-008 || exit 1; P=$1
test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present"; exit 3; }
scp -q lockmod.py lockrow.py target:p4/
for L in caps num; do
  ssh target "python3 ~/p4/lockmod.py $L on"
  bash run.sh $P-$L row1.py $P-$L 4 && python3 read1.py rows/$P-$L.txt rows/$P-$L.trace > rows/$P-$L-read.txt
  ssh target "python3 ~/p4/lockmod.py $L off"
done
bash run.sh $P-lock lockrow.py $P-lock && python3 keys.py rows/$P-lock.txt rows/$P-lock.trace 38 13 0 > rows/$P-lock-read.txt
scp -q target:p4/$P-lock-unlocked.png pics/
