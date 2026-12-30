#!/bin/bash
# all.sh - target: end.py for each program of the desktop, in the running session
export LC_ALL=C XDG_RUNTIME_DIR=/run/user/1000
E="python3 $HOME/p4/end.py"
date -u '+%F %TZ'
$E nemo-desktop "nemo-desktop"
$E unity-indicator-appearance "unity-indicator-appearance"
$E update-notifier "/usr/bin/update-notifier"
$E polkit-agent "polkit-gnome-authentication-agent-1"
$E nm-applet "nm-applet"
$E indicator-application "indicator-application-service"
$E indicator-messages "ayatana-indicator-messages-service"
$E mount-helper "unity-fallback-mount-helper"
$E alarm-notify "evolution-alarm-notify"
$E zeitgeist-datahub "zeitgeist-datahub"
$E notify-osd "/usr/libexec/notify-osd"
$E unity-settings-daemon "unity-settings-daemon/unity-settings-daemon"
for i in bluetooth datetime keyboard power printers session sound; do $E indicator-$i "indicator-$i-service" 1; done
$E hud "hud/hud-service" 1
$E window-stack-bridge "window-stack-bridge" 1
$E zeitgeist-daemon "/usr/bin/zeitgeist-daemon" 1
date -u '+%F %TZ'
