#!/bin/bash
# pkg.sh RUN NAME:SETTER:CHECK:SECONDS... - builder: each row one fresh boot of target2 with the INSTALLED unity; results come to builder at once
RUN=$1; shift; . ~/work/b/rows-ready/lib.sh; W=~/work/b/1223-004/pkg; F=$OUT/results.txt
ssh $G 'mkdir -p ~/rows/pkg'; scp -q $W/{stub,lay.sh,rows-bind.service,more.sh} ~/work/b/1223-004/rows/state.sh $G:rows/pkg/
for x in "$@"; do
  IFS=: read -r n s c t <<< "$x"; su_g sh /home/mike/rows/pkg/lay.sh $s $c || stop lay
  o=$(bootid); su_g systemctl reboot 2>/dev/null; sleep 4; newboot "$o"; sleep ${t:-90}
  say "row $n (setter $s, check $c)"; { ssh $G "bash ~/rows/pkg/state.sh mike $n" | grep -v '^setter started\|^check started'; ssh $G "bash ~/rows/pkg/more.sh"; } 2>&1 | tee -a $F
  su_g "journalctl -b --no-pager -o short-precise" > $OUT/$n-journal.txt
done
say "PKG ROWS DONE"
