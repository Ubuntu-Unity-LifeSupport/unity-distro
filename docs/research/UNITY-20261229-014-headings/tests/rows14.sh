#!/bin/bash
# rows14.sh open LANG [PAGE] | close | names | find TEXT - target: System Settings in a language given by LANGUAGE, or one page of it; "names": headings and pages as the accessibility tree has them
export XDG_RUNTIME_DIR=/run/user/1000
S=$(dirname "$0")/s.sh
case $1 in
open) bash "$S" gsettings get org.gnome.desktop.session idle-delay >/dev/null
  for p in $(ps -C unity-control-c -o pid=); do kill "$p"; done; sleep 1
  bash "$S" systemd-run --user --quiet --collect --setenv=LANGUAGE="$2" unity-control-center ${3:+"$3"}
  sleep 5; ps -C unity-control-c -o pid=,args= ;;
close) for p in $(ps -C unity-control-c -o pid=); do kill "$p"; done; sleep 1; ps -C unity-control-c -o pid= || echo closed ;;
names) bash "$S" python3 "$(dirname "$0")/names14.py" ;;
esac
