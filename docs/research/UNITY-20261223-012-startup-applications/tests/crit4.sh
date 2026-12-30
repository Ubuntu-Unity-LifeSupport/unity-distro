#!/bin/bash
# crit4.sh - target: after "crit.sh start" (dialog open): the dialog ended with a program selected and on the page "command", by Cancel and by another page
C="bash $HOME/p4/crit.sh"
pid() { ps -C unity-control-center -o pid= | xargs; }
echo "process $(pid)"
$C click 620 437; $C click 718 668; echo "1 program selected, Cancel: $(pid)"
$C plus; $C click 785 290; $C click 718 668; echo "2 command page, Cancel: $(pid)"
$C plus; $C click 620 437; $C away; echo "3 program selected, another page: $(pid)"
$C back; $C plus; $C click 785 290; $C away; echo "4 command page, another page: $(pid)"
$C back; $C look
