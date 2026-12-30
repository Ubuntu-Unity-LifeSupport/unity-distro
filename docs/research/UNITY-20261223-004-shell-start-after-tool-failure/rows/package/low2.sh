#!/bin/bash
# low2.sh - builder: as low.sh, the failing tool only, with the full profile in BOTH places (the key and compiz' own file), checked before the boot. Before it the two-fault state is put back.
bash ~/work/b/1223-004/pkg/both.sh off || exit 1
RUN=n33low2; . ~/work/b/rows-ready/lib.sh; F=$OUT/results.txt
X='export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus;'; C='.config/compiz-1/compizconfig/config'
su_g sh /home/mike/rows/pkg/lay.sh fail real || stop lay
su_g systemctl stop lightdm; sleep 6
ssh $G "$X gsettings set com.canonical.Unity lowgfx true; sleep 2; echo \"stored before the boot: lowgfx \$(gsettings get com.canonical.Unity lowgfx), key \$(gsettings get org.compiz current-profile), compiz \$(pidof compiz || echo none), file: \$(tr '\n' ' ' < $C)\"" | tee -a $F
grep -q "lowgfx true, key 'unity', compiz none, file: .general_ubuntu. profile = unity " $F || stop "not the wanted state"
o=$(bootid); su_g systemctl reboot 2>/dev/null; sleep 4; newboot "$o"; sleep 80
say "row low2-fail"; { ssh $G "bash ~/rows/pkg/state.sh mike low2-fail" | grep -v '^setter started\|^check started'; ssh $G "bash ~/rows/pkg/more.sh"; } 2>&1 | tee -a $F
su_g "journalctl -b --no-pager -o short-precise" > $OUT/low2-fail-journal.txt
grep -E "Using compiz profile|Switched to profile|compiz\[.*Profile  " $OUT/low2-fail-journal.txt | cut -c1-150 | tee -a $F
su_g sh /home/mike/rows/pkg/lay.sh off; ssh $G "$X gsettings reset com.canonical.Unity lowgfx"; sleep 6
reboot_after_logs low2; desktop; sleep 5; ssh $G "$X gsettings get com.canonical.Unity lowgfx; gsettings get org.compiz current-profile; tr '\n' ' ' < $C; grep -c /opt/rows /proc/mounts" | tr '\n' ' '; echo; say "LOW2 DONE"
