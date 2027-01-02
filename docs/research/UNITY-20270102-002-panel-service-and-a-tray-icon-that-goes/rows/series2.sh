#!/bin/bash
# series2.sh - builder: the service of commit 6c7f7be9 (ups-fixed2, c67d684d) on target2 with the package +unity37; twice the rounds, then the menus of windows; package back
G=target2; echo "commit 6c7f7be9, file $(md5sum /home/claude/work/b/0102-002/ups-fixed2 | cut -c1-8)"
for k in 1 2; do echo "===== fixed2, run $k"; ssh $G "bash rows/put.sh ~/rows/ups-fixed2; bash rows/trayrow.sh 12" 2>&1 | cut -c1-260; done
echo "===== menus of windows"; ssh $G 'bash rows/orca.sh 8; bash rows/put.sh package; ls /var/crash'; echo SERIESDONE
