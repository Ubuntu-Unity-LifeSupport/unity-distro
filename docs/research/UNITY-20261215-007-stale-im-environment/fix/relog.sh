#!/bin/bash
# relog.sh MODE - UNITY-20261215-007 on target2 (as mike over ssh): set the im-config mode MODE (ibus|fcitx5|none),
# then log the seat0 Unity session out the way the session menu does (cinnamon-session-quit --logout --no-prompt, with
# the session's DISPLAY and bus), and wait until the session's cinnamon-session has exited and the greeter runs. The
# next login is made at the greeter with real keys. Prints the times.
set -u
M=${1:?ibus|fcitx5|none}
im-config -n "$M" >/dev/null 2>&1; echo "== relog $M $(date -u +%T): ~/.xinputrc $(grep -v '^#' ~/.xinputrc | tr '\n' ' ')"
cp=$(pgrep -u mike -x compiz | head -1)
cs=$(pgrep -u mike -x cinnamon-sessio | tr '\n' ' ')
export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS)=')
echo "  logout requested $(date -u +%T.%N | cut -c1-12) (compiz $cp, cinnamon-session $cs)"
cinnamon-session-quit --logout --no-prompt >/dev/null 2>&1 &
for i in $(seq 1 120); do [ -z "$(pgrep -u mike -x cinnamon-sessio)" ] && pgrep -x lightdm-gtk-gre >/dev/null && break; sleep 0.5; done
echo "  cinnamon-session gone and greeter up $(date -u +%T.%N | cut -c1-12): cinnamon-session '$(pgrep -u mike -x cinnamon-sessio | tr '\n' ' ')', greeter $(pgrep -x lightdm-gtk-gre)"
echo "  manager env now: $(systemctl --user show-environment | grep -E '^(GTK_IM_MODULE|QT_IM_MODULE|XMODIFIERS|CLUTTER_IM_MODULE|SDL_IM_MODULE)=' | sort | tr '\n' ' ')"
