#!/bin/bash
# series.sh - builder: the same rounds without the repair and, twice, with it; then the menus of windows; the package's file back at the end
G=target2; for f in "without 12" "fixed 12" "fixed 12"; do set -- $f; echo "===== $1"; ssh $G "bash rows/put.sh ~/rows/ups-$1; bash rows/trayrow.sh $2" 2>&1 | cut -c1-260; done
echo "===== fixed, menus of windows"; ssh $G 'bash rows/orca.sh 8; bash rows/put.sh package; ls /var/crash'; echo SERIESDONE
