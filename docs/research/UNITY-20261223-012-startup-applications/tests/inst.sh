#!/bin/bash
# inst.sh [off] - target: prototype of the page next to the installed package. Files are put in place by a rename, as dpkg does it:
# "cp" over the .mo in use changed the memory of running programs, bamfdaemon ended by SIGSEGV on 29 December 22:52:32 local (own fault, no defect).
S() { echo 2020 | sudo -S -p "" "$@"; }; P=/usr/lib/x86_64-linux-gnu/unity-control-center-1/panels; M=/usr/share/locale/ru/LC_MESSAGES/unity-control-center.mo
put() { S install -m 644 "$1" "$2.new" && S mv "$2.new" "$2"; }
if [ "$1" = off ]; then S rm -f $P/libstartup.so /usr/share/applications/unity-startup-panel.desktop; put ~/p4/ucc-ru.mo.orig $M; exit; fi
[ -e ~/p4/ucc-ru.mo.orig ] || cp $M ~/p4/ucc-ru.mo.orig
put ~/p4/startup/libstartup.so $P/libstartup.so; put ~/p4/startup/ru.mo $M; put ~/p4/startup/unity-startup-panel.desktop /usr/share/applications/unity-startup-panel.desktop
