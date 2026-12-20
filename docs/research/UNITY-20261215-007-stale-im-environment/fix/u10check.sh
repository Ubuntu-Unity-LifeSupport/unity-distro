#!/bin/bash
# u10check.sh LABEL - UNITY-20261215-007, short repeat with unity-session 49.4+unity10 installed (as mike over ssh on
# target2): envq.sh, then
#   - the installed package and the sha256 of /usr/libexec/run-systemd-session;
#   - the five login-session variables in the user manager (must be absent);
#   - DISPLAY/XAUTHORITY of the manager against each running graphical session of mike, and the session's display;
#   - unity-indicator-appearance: its processes, their DISPLAY, the unit state and restarts, and its journal lines of
#     the last 3 minutes (a crash loop shows here).
set -u
bash ~/p1/envq.sh "${1:-}"
echo "  unity-session $(dpkg-query -W -f='${Version}' unity-session), run-systemd-session $(sha256sum /usr/libexec/run-systemd-session | cut -c1-12)"
echo "  manager XDG_*: $(systemctl --user show-environment | grep -E '^XDG_(SEAT|SEAT_PATH|SESSION_ID|SESSION_PATH|VTNR)=' | tr '\n' ' ')"
for s in $(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0" && $6=="user"{print $1}'); do
  echo "  session $s: Display $(loginctl show-session $s -p Display --value) VT $(loginctl show-session $s -p VTNr --value) Active $(loginctl show-session $s -p Active --value)"
done
u=$(systemctl --user list-units --all --no-legend --plain '*indicator-appearance*' | awk '{print $1}' | head -1)
echo "  indicator-appearance unit: ${u:-none} $( [ -n "$u" ] && systemctl --user show "$u" -p ActiveState -p SubState -p NRestarts -p ExecMainStartTimestamp | tr '\n' ' ')"
for p in $(pgrep -u mike -f 'indicator-appearance' | grep -vx $$); do
  [ -r /proc/$p/environ ] && echo "  pid $p $(cat /proc/$p/comm): $(tr '\0' '\n' < /proc/$p/environ | grep -E '^DISPLAY=')"
done
echo "  indicator-appearance journal (3 min): $(journalctl --user --since -3min --no-pager -o cat 2>/dev/null | grep -ciE 'indicator-appearance.*(fail|error|abort|dump|exit)') error lines; $(journalctl --user --since -3min --no-pager -o cat 2>/dev/null | grep -iE 'indicator-appearance' | tail -3 | cut -c1-160 | tr '\n' '|')"
