#!/bin/bash
# UNITY-20261219-001: one passive logout through the session manager, as the indicator's "Log Out" item does (no confirmation dialog).
# Writes a marker line to the journal first so lout-check.sh can read only what follows.
TAG=$1
logger -t a-1219 "EVENT $TAG logout start"
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
timeout 10 gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager --method org.gnome.SessionManager.Logout 1
echo "logout requested rc=$?"
