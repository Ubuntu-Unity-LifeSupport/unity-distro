#!/bin/bash
# before2.sh PREFIX - builder: rows 9 (first Super press after a login), 13 (fr/us) and 11/16 (an icon removed).
cd /home/claude/work/a/1225-008 || exit 1; P=$1
test ! -e /home/claude/coordinator/PAUSE || { echo "PAUSE file present"; exit 3; }
ssh target 'bash ~/p4/relogin.sh 2>&1 | tail -1'
bash run.sh $P-first row1.py $P-first 0 first && python3 read1.py rows/$P-first.txt rows/$P-first.trace > rows/$P-first-read.txt
bash run.sh $P-layout layout.py $P-layout && python3 keys.py rows/$P-layout.txt rows/$P-layout.trace 38 24 > rows/$P-layout-read.txt
bash run.sh $P-icon icon.py $P-icon && python3 keys.py rows/$P-icon.txt rows/$P-icon.trace 13 12 14 > rows/$P-icon-read.txt
scp -q "target:p4/$P-icon-*.png" pics/; ls pics/$P-icon-*.png | wc -l
