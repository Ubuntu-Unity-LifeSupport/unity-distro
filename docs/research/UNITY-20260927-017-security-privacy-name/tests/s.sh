#!/bin/bash
# s.sh CMD... - target, as mike over ssh: CMD with the session's environment
export DISPLAY=:0 XAUTHORITY=/home/mike/.Xauthority XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
exec "$@"
