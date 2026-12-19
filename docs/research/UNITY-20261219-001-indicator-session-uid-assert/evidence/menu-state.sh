#!/bin/bash
# UNITY-20261219-001: read-only view of indicator-session's exported state for the current user:
# the "switch-to-user" related actions and the user items of the desktop menu (labels, logged-in marks).
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus
N=com.canonical.indicator.session
echo "indicator pid $(ps -C indicator-sessi -o pid= | tr -d ' ') ($(dpkg-query -W -f '${Version}' indicator-session))"
gdbus call --session --dest $N --object-path /com/canonical/indicator/session --method org.gtk.Actions.Describe switch-to-user 2>&1 | cut -c1-300
gdbus call --session --dest $N --object-path /com/canonical/indicator/session/desktop --method org.gtk.Menus.Start "[0,1,2,3,4,5,6,7,8]" 2>&1 \
  | grep -oE "'label': <'[^']*'>|'action': <'indicator.switch-to-user'>|'target': <'[^']*'>" | tr '\n' ' ' | cut -c1-900
echo
gdbus call --session --dest $N --object-path /com/canonical/indicator/session --method org.gtk.Actions.DescribeAll 2>&1 | grep -oE "'switch-to-user'|'switch-to-screensaver'|'switch-to-greeter'" | sort -u | tr '\n' ' '
echo
