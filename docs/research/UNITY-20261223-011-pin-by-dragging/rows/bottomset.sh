#!/bin/bash
# bottomset.sh - guest: what bottom.sh expects: launcher at the bottom, calculator and pluma run, the Dash open with xterm; a picture
export LC_ALL=C; export $(tr '\0' '\n' < /proc/$(pidof compiz)/environ | grep -E '^(DISPLAY|XAUTHORITY|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS)=')
gsettings set com.canonical.Unity.Launcher launcher-position Bottom; sleep 3
for p in mate-calc pluma; do systemd-run --user --quiet --collect --setenv=DISPLAY=$DISPLAY --setenv=XAUTHORITY=$XAUTHORITY $p; sleep 4; done; bash ~/rows/open.sh xterm > /dev/null; gnome-screenshot -f ~/rows/log/more/bottom-start.png 2>/dev/null
