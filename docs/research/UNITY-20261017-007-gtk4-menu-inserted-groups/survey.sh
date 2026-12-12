#!/bin/bash
# survey.sh - UNITY-20261017-007 on target2 (as mike over ssh): which GTK 4 applications name actions of groups
# inserted on a widget (gtk_widget_insert_action_group) in their exported menus, which unity-gtk4-menu cannot reach.
# Each application is started in the Unity session with the library's log, left 12 s, and closed (SIGTERM). The log
# lines "<name> has a prefix the global menu cannot reach" are counted by prefix. Ordinary use only.
#   setup   the live archive (unity-gtk4-menu, gtk-nocsd) and the applications
#   run     the survey
set -u
APPS="epiphany gnome-sudoku gnome-2048 deja-dup dconf-editor seahorse gnome-taquin papers"
PKGS="epiphany-browser gnome-sudoku gnome-2048 deja-dup dconf-editor seahorse gnome-taquin papers"
case $1 in
setup)
  echo "== setup $(date -u +%FT%TZ), boot $(uptime -s)"; ls -d ~/.dirty 2>&1 | sed 's/^/  /'; touch ~/.dirty
  sudo install -D -m644 ~/p1/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
  printf '%s\n' 'Types: deb' 'URIs: http://192.168.56.10:8080/' 'Suites: resolute' 'Components: main' \
    'Architectures: amd64' 'Signed-By: /etc/apt/keyrings/unity-distro.asc' | sudo tee /etc/apt/sources.list.d/unity-distro.sources > /dev/null
  sudo apt-get update -q > ~/p1/upd.log 2>&1; echo "  update rc=$?"
  sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=900 full-upgrade -y -q > ~/p1/fu.log 2>&1; echo "  full-upgrade rc=$?"
  sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=900 install -y -q $PKGS > ~/p1/inst.log 2>&1; echo "  install rc=$?"
  dpkg-query -W libunity-gtk4-menu0 libgtk-nocsd0 libgtk-4-1 $PKGS 2>&1 | sed 's/^/  /'
  ;;
run)
  cp=$(pgrep -x compiz | head -1)
  export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR|LD_PRELOAD|XDG_CURRENT_DESKTOP|XDG_SESSION_DESKTOP|DESKTOP_SESSION|GTK_MODULES|UBUNTU_MENUPROXY|XDG_DATA_DIRS)=')
  echo "== survey $(date -u +%FT%TZ), boot $(uptime -s); LD_PRELOAD=${LD_PRELOAD:-}; $(dpkg-query -W -f='libunity-gtk4-menu0 ${Version}' libunity-gtk4-menu0)"
  for a in $APPS; do
    log=/tmp/survey-$a.log; rm -f $log
    UNITY_GTK4_MENU_DEBUG=1 UNITY_GTK4_MENU_LOG=$log setsid nohup $a > /tmp/survey-$a.out 2>&1 < /dev/null &
    pid=$!; sleep 12
    total=$(grep -c "cannot reach" $log 2>/dev/null); total=${total:-0}
    echo "  $a: menu filled $(grep -c 'menubar filled' $log 2>/dev/null); unreachable names $total: $(grep -o '[a-z-]*\.[A-Za-z0-9_-]* has a prefix the global menu cannot reach' $log 2>/dev/null | cut -d' ' -f1 | sort -u | xargs echo)"
    kill $pid 2>/dev/null; pkill -x -n "$a" 2>/dev/null; sleep 2
  done
  ;;
esac
