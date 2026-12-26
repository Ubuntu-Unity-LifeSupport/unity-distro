#!/bin/bash
# after.sh PREFIX - builder: all rows of UNITY-20261225-008 on what is installed on target now, under count.bt.
cd /home/claude/work/a/1225-008 || exit 1; P=$1
chk() { test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present, stopping before $1"; exit 3; }; }
chk start; scp -q row1.py layout.py icon.py many.py lockmod.py lockrow.py shortcuts.py target:p4/
ssh target 'echo "installed: unity $(dpkg-query -W -f "\${Version}" unity); compiz age $(ps -o etimes= -p $(pidof compiz)) s; deleted maps: $(sudo grep -c "(deleted)" /proc/$(pidof compiz)/maps)"'
echo "== first press of the session"; bash run.sh $P-first row1.py $P-first 0 first && python3 read1.py rows/$P-first.txt rows/$P-first.trace > rows/$P-first-read.txt; cat rows/$P-first-read.txt | cut -c1-240
chk row1; echo "== row 1"; bash run.sh $P-row1 row1.py $P-row1 8 && python3 read1.py rows/$P-row1.txt rows/$P-row1.trace > rows/$P-row1-read.txt; grep "^A/\|^N4/\|^per Super" rows/$P-row1-read.txt
chk layout; echo "== layout"; bash run.sh $P-layout layout.py $P-layout && python3 keys.py rows/$P-layout.txt rows/$P-layout.trace 38 24 > rows/$P-layout-read.txt; cut -c1-250 rows/$P-layout-read.txt
chk many; echo "== 200 presses"; bash run.sh $P-many many.py $P-many 200 && python3 read1.py rows/$P-many.txt rows/$P-many.trace > rows/$P-many-read.txt; grep "^A/\|^N4/\|^per Super" rows/$P-many-read.txt; tail -1 rows/$P-many.txt | cut -c1-160
chk icon; echo "== icon removed (after the 200 presses)"; bash run.sh $P-icon icon.py $P-icon && python3 keys.py rows/$P-icon.txt rows/$P-icon.trace 13 12 14 > rows/$P-icon-read.txt; cut -c1-290 rows/$P-icon-read.txt; scp -q "target:p4/$P-icon-*.png" pics/
for L in caps num; do chk $L; echo "== $L lock on"; ssh target "python3 ~/p4/lockmod.py $L on"
  bash run.sh $P-$L row1.py $P-$L 4 && python3 read1.py rows/$P-$L.txt rows/$P-$L.trace > rows/$P-$L-read.txt; ssh target "python3 ~/p4/lockmod.py $L off"; grep "^A/\|^N4/\|^per Super" rows/$P-$L-read.txt; done
chk lock; echo "== lock and unlock"; bash run.sh $P-lock lockrow.py $P-lock && python3 keys.py rows/$P-lock.txt rows/$P-lock.trace 38 13 0 > rows/$P-lock-read.txt; cut -c1-260 rows/$P-lock-read.txt; grep "after\|end" rows/$P-lock.txt | cut -c1-120; scp -q target:p4/$P-lock-unlocked.png pics/
chk shortcuts; echo "== every shortcut"; ssh target "cd ~/p4; export DISPLAY=:0; python3 shortcuts.py $P-sc" 2>&1 | cut -c1-200 > rows/$P-shortcuts.txt; cat rows/$P-shortcuts.txt; scp -q "target:p4/$P-sc-*.png" pics/
( cd pics && montage $P-sc-us-*.png -resize 320x -tile 5x4 -geometry +2+2 ../rows/$P-sc-us.png && montage $P-sc-ru-*.png -resize 320x -tile 5x4 -geometry +2+2 ../rows/$P-sc-ru.png && montage $P-icon-[1-7].png -resize 400x -tile 4x2 -geometry +2+2 ../rows/$P-icon.png )
ssh target 'for p in $(pidof soffice.bin); do kill $p; done; export DISPLAY=:0; python3 ~/p4/kb.py wins | grep -v "unity-\|Hud\|Xdnd"'
echo "== done $(date -u +%FT%TZ)"
