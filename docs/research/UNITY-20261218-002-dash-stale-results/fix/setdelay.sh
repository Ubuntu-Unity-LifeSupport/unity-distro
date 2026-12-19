#!/bin/bash
# setdelay.sh N|off - UNITY-20261218-002 (from UNITY-20261215-004) on target2 (as mike over ssh), test-only: with N, write a copy of the
# Applications scope's D-Bus service file to ~/.local/share/dbus-1/services that starts the scope N s late, for the
# next cold boot's first search (C-c: N=7, a 5-10 s first search; C6: N=13, past the 10 s deadline). With off, remove
# it. Prints the file in effect. The copy is removed after each such boot; Clean-2 has none.
set -u
O=/home/mike/.local/share/dbus-1/services; F=$O/unity-scope-applications.service
case ${1:?N or off} in
  off) rm -f $F; echo "  delay override removed; files left: $(ls $O 2>/dev/null | wc -l)";;
  *) mkdir -p $O
     EXEC=$(sed -n 's/^Exec=//p' /usr/share/dbus-1/services/unity-scope-applications.service)
     printf '%s\n' '[D-BUS Service]' 'Name=com.canonical.Unity.Scope.Applications' "Exec=/bin/sh -c 'sleep $1; exec $EXEC'" > $F
     echo "  delay override written ($(date -u +%T)Z):"; sed 's/^/    /' $F;;
esac
