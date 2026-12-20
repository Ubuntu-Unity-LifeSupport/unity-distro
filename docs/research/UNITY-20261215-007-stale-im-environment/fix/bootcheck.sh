#!/bin/bash
# bootcheck.sh LABEL - UNITY-20261215-007 on target2 (as mike over ssh), about 60 s after an autologin boot: did the
# Unity shell start? unity7.service state and its compiz, the XSMP error lines of this boot, the installed
# unity-session and the run-systemd-session hash, SESSION_MANAGER in the manager against the running cinnamon-session.
set -u
echo "== bootcheck ${1:-} $(date -u +%FT%TZ) boot $(uptime -s)"
echo "  unity-session $(dpkg-query -W -f='${Version}' unity-session), run-systemd-session $(sha256sum /usr/libexec/run-systemd-session | cut -c1-12)"
echo "  unity7: $(systemctl --user show unity7.service -p ActiveState -p SubState -p Result -p NRestarts | tr '\n' ' ') compiz $(pgrep -u mike -x compiz | tr '\n' ' ')"
echo "  XSMP lines this boot: $(journalctl --user -b --no-pager -o cat | grep -c 'XSMP error')"
journalctl --user -b --no-pager -o short-precise | grep -A4 'XSMP error' | cut -c1-160 | sed 's/^/    /'
echo "  manager $(systemctl --user show-environment | grep ^SESSION_MANAGER=); cinnamon-session $(pgrep -u mike -x cinnamon-sessio | tr '\n' ' ')"
