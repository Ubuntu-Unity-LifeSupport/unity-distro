#!/bin/bash
# low.sh - builder: low graphics wanted while the FULL profile is stored, so that the profile tool is needed; once with the working tool, once with the failing one. The settings are written while no session runs.
RUN=n33low; . ~/work/b/rows-ready/lib.sh; F=$OUT/results.txt
X='export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus;'
for m in real fail; do
  su_g sh /home/mike/rows/pkg/lay.sh $m real || stop lay
  su_g systemctl stop lightdm; sleep 6
  ssh $G "$X [ -z \"\$(pidof compiz)\" ] && gsettings set com.canonical.Unity lowgfx true && gsettings set org.compiz current-profile unity; sleep 2; echo \"stored before the boot: lowgfx \$(gsettings get com.canonical.Unity lowgfx), profile \$(gsettings get org.compiz current-profile), compiz \$(pidof compiz || echo none)\"" | tee -a $F
  o=$(bootid); su_g systemctl reboot 2>/dev/null; sleep 4; newboot "$o"; sleep 80
  say "row low-$m"; { ssh $G "bash ~/rows/pkg/state.sh mike low-$m" | grep -v '^setter started\|^check started'; ssh $G "bash ~/rows/pkg/more.sh"; } 2>&1 | tee -a $F
  su_g "journalctl -b --no-pager -o short-precise" > $OUT/low-$m-journal.txt
  grep -E "Using compiz profile|Switched to profile|compiz\[.*Profile  |setter failed" $OUT/low-$m-journal.txt | cut -c1-150 | tee -a $F
done
su_g sh /home/mike/rows/pkg/lay.sh off
ssh $G "$X gsettings reset com.canonical.Unity lowgfx"; sleep 6
reboot_after_logs low; desktop; sleep 5; ssh $G "$X gsettings get com.canonical.Unity lowgfx; gsettings get org.compiz current-profile; grep -c /opt/rows /proc/mounts" | tr '\n' ' '; echo; say "LOW ROWS DONE"
