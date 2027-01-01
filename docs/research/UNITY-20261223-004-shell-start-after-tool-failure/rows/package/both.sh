#!/bin/bash
# both.sh on|off - builder: two faults at once on +unity33: Unity's plugin switched off in the profile AND the check failing. "on" leaves the machine in that state for pictures and keys, "off" puts everything back.
RUN=n33both; . ~/work/b/rows-ready/lib.sh; F=$OUT/results.txt; P=/org/compiz/profiles/unity/plugins/core/active-plugins
X='export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus;'
if [ "$1" = on ]; then
  su_g sh /home/mike/rows/pkg/lay.sh real fail || stop lay
  su_g systemctl stop lightdm; sleep 6
  ssh $G "$X dconf read $P > ~/rows/pkg/active; cat ~/rows/pkg/active" > $OUT/active-before.txt; grep -q unityshell $OUT/active-before.txt || stop "no plugin list"
  python3 -c "import ast,sys; l=ast.literal_eval(open(sys.argv[1]).read()); l.remove('unityshell'); print(l)" $OUT/active-before.txt > $OUT/active-off.txt; scp -q $OUT/active-off.txt $G:rows/pkg/
  ssh $G "$X dconf write $P \"\$(cat ~/rows/pkg/active-off.txt)\"; dconf read $P | grep -c unityshell"
  o=$(bootid); su_g systemctl reboot 2>/dev/null; sleep 4; newboot "$o"; sleep 80
  say "row both"; { ssh $G "bash ~/rows/pkg/state.sh mike both" | grep -v '^setter started\|^check started'; ssh $G "bash ~/rows/pkg/more.sh"; } 2>&1 | tee -a $F
else
  su_g "journalctl -b --no-pager -o short-precise" > $OUT/both-journal.txt
  su_g sh /home/mike/rows/pkg/lay.sh off; su_g systemctl stop lightdm; sleep 6
  ssh $G "$X dconf write $P \"\$(cat ~/rows/pkg/active)\"; dconf read $P" > $OUT/active-after.txt; cmp $OUT/active-before.txt $OUT/active-after.txt || stop "the list is not back"
  o=$(bootid); su_g systemctl reboot 2>/dev/null; sleep 4; newboot "$o"; desktop; say "BACK: desktop there, stand-ins $(ssh $G 'grep -c /opt/rows /proc/mounts')"
fi
