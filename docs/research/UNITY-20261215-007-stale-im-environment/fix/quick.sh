#!/bin/bash
# quick.sh MODE [terminate] - UNITY-20261215-007 on target2 (as mike over ssh): set the im-config mode, then end the
# seat0 Unity session 4 s later from a transient user unit (so no ssh session is open at that moment): by default the
# way the session menu does (cinnamon-session-quit --logout --no-prompt), with "terminate" by loginctl
# terminate-session (the E4 path). The login is made at the greeter with real keys right after.
set -u
M=${1:?ibus|fcitx5|none}; HOW=${2:-menu}
im-config -n "$M" >/dev/null 2>&1
cp=$(pgrep -u mike -x compiz | head -1)
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS)=')
S=$(loginctl list-sessions --no-legend | awk '$4=="seat0" && $3=="mike"{print $1}')
if [ "$HOW" = terminate ]; then cmd="/usr/bin/loginctl terminate-session $S"; else cmd="/usr/bin/cinnamon-session-quit --logout --no-prompt"; fi
systemd-run --user --quiet --on-active=4 --timer-property=AccuracySec=100ms --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY $cmd
echo "== quick $M $HOW $(date -u +%T)+4s: session $S, manager pid $(systemctl show user@1000.service -p MainPID --value), run-systemd-session $(sha256sum /usr/libexec/run-systemd-session | cut -c1-12)"
