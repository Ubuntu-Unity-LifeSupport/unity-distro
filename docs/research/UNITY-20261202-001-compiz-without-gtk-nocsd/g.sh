#!/bin/bash
# g.sh STEP - UNITY-20261202-001 on target2 (as mike over ssh): GTK-NoCSD inert in compiz. Passive observation and
# ordinary use only (xdotool keys and clicks, systemctl, kill -SEGV as an ordinary signal, bpftrace uprobes without -p).
#   setup      the live archive; libgtk-nocsd0 and unity from it; bpftrace, xdotool, gnome-calculator, gnome-text-editor
#   state TAG  compiz's identity, SigCgt, LD_PRELOAD; the GTK-NoCSD watcher, if any; the journal line
#   apps TAG   gedit (GTK 3) and gnome-calculator (GTK 4) started from the dash, LibreOffice Writer from the launcher:
#              their LD_PRELOAD, GTK_CSD and cgroup; a screenshot of each window
#   probe TAG  uprobes on GTKNoCSDMagic and GTKNoCSDGetReferences (by full library path, filtered by comm) across
#              `systemctl --user restart unity7.service` and the dash, launcher and a panel menu; then a GTK 3 control
#   segv TAG   kill -SEGV to compiz: who restarts it (systemd or a watcher), then the state again
set -u
LIB=/usr/lib/x86_64-linux-gnu/libgtk-nocsd.so.0
env_session() {
  local cp; cp=$(pgrep -x compiz | head -1)
  export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
}
up() { cut -d' ' -f1 /proc/uptime; }
mark() { echo "  [$(up) s, $(date -u +%T)Z] $1"; }
watchers() { ps -eo pid,ppid,args | grep -F "libgtk-nocsd" | grep -v -F "grep" | grep -E "ld-linux|ld\.so" | sed 's/^/    watcher: /'; }
state() {
  local cp; cp=$(pgrep -x compiz | head -1)
  mark "$1: compiz $cp exe $(readlink /proc/$cp/exe); cmdline $(tr '\0' ' ' < /proc/$cp/cmdline)"
  local sig; sig=$(awk '/^SigCgt/ {print $2}' /proc/$cp/status)
  echo "    SigCgt $sig; SIGSEGV caught: $(( (0x$sig >> 10) & 1 ))"
  echo "    LD_PRELOAD=$(tr '\0' '\n' < /proc/$cp/environ | sed -n 's/^LD_PRELOAD=//p'); $(dpkg-query -W -f='libgtk-nocsd0 ${Version}' libgtk-nocsd0)"
  echo "    watchers: $(watchers | wc -l)"; watchers
  echo "    journal: $(journalctl --user -b --no-pager -q -u unity7.service | grep -c 'GTK-NoCSD: inactive in compiz') 'inactive in compiz' lines in this boot"
}
dash_launch() {   # $1 search text, $2 process name
  xdotool key super; sleep 2; xdotool type --delay 80 "$1"; sleep 2; xdotool key Return; sleep 6
  local p; p=$(pgrep -n -x "$2")
  mark "from the dash: $2 ${p:-none}"
  [ -n "$p" ] || return
  echo "    LD_PRELOAD=$(tr '\0' '\n' < /proc/$p/environ | sed -n 's/^LD_PRELOAD=//p'); GTK_CSD=$(tr '\0' '\n' < /proc/$p/environ | sed -n 's/^GTK_CSD=//p')(set: $(tr '\0' '\n' < /proc/$p/environ | grep -c '^GTK_CSD='))"
  echo "    cgroup $(cat /proc/$p/cgroup); maps libgtk-nocsd: $(grep -c libgtk-nocsd /proc/$p/maps)"
}
case $1 in
setup)
  echo "== setup $(date -u +%FT%TZ), boot $(uptime -s)"; ls -d ~/.dirty 2>&1 | sed 's/^/  /'; touch ~/.dirty
  sudo install -D -m644 ~/p1/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
  printf '%s\n' 'Types: deb' 'URIs: http://192.168.56.10:8080/' 'Suites: resolute' 'Components: main' \
    'Architectures: amd64' 'Signed-By: /etc/apt/keyrings/unity-distro.asc' | sudo tee /etc/apt/sources.list.d/unity-distro.sources > /dev/null
  sudo apt-get update -q > ~/p1/upd.log 2>&1; echo "  update rc=$?"
  sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=900 install -y -q libgtk-nocsd0 unity bpftrace xdotool gnome-calculator gedit > ~/p1/inst.log 2>&1; echo "  install rc=$?"
  dpkg-query -W libgtk-nocsd0 unity compiz-core gnome-calculator gedit bpftrace | sed 's/^/  /'
  cat /usr/lib/environment.d/50-gtk-nocsd.conf | sed 's/^/  environment.d: /'
  ;;
state) env_session; echo "== state $2 $(date -u +%FT%TZ), boot $(uptime -s)"; state "$2" ;;
apps)
  env_session; echo "== apps $2 $(date -u +%FT%TZ)"
  dash_launch gedit gedit
  gnome-screenshot -f ~/p1/shot-$2-gedit.png 2>/dev/null; pkill -x gedit; sleep 2
  dash_launch calculator gnome-calculato
  gnome-screenshot -f ~/p1/shot-$2-calculator.png 2>/dev/null; pkill -x gnome-calculato; sleep 2
  xdotool mousemove 32 120 click 1; sleep 10; p=$(pgrep -n -x soffice.bin)
  mark "from the launcher: soffice.bin ${p:-none}"
  [ -n "$p" ] && echo "    LD_PRELOAD=$(tr '\0' '\n' < /proc/$p/environ | sed -n 's/^LD_PRELOAD=//p'); GTK_CSD set: $(tr '\0' '\n' < /proc/$p/environ | grep -c '^GTK_CSD='); cgroup $(cat /proc/$p/cgroup); maps libgtk-nocsd: $(grep -c libgtk-nocsd /proc/$p/maps)"
  [ -n "$p" ] && kill $p; sleep 2
  state "after the apps"
  ;;
probe)
  env_session; echo "== probe $2 $(date -u +%FT%TZ)"
  sudo nohup bpftrace -B line -e "
uprobe:$LIB:GTKNoCSDMagic { printf(\"%s %d GTKNoCSDMagic\n\", comm, pid); }
uprobe:$LIB:GTKNoCSDGetReferences { @refs[comm] = count(); }
END { print(@refs); }" > /tmp/g-probe-$2.txt 2>&1 < /dev/null &
  for i in $(seq 60); do grep -q Attached /tmp/g-probe-$2.txt 2>/dev/null && break; sleep 0.5; done
  mark "bpftrace: $(head -1 /tmp/g-probe-$2.txt)"
  systemctl --user restart unity7.service; sleep 15; env_session; mark "unity7 restarted"
  xdotool key super; sleep 2; xdotool key Escape; sleep 1
  xdotool mousemove 32 300 click 1; sleep 3; xdotool key Escape; sleep 1
  xdotool mousemove 1160 14 click 1; sleep 2; xdotool key Escape; sleep 1
  mark "dash, launcher and a panel menu used"
  gedit > /dev/null 2>&1 & c=$!; sleep 6; kill $c 2>/dev/null; sleep 1
  mark "GTK 3 control (gedit from the shell)"
  for p in $(pgrep -x bpftrace); do sudo kill -INT $p; done; sleep 2
  echo "-- probes (comm pid)"; grep -v Attached /tmp/g-probe-$2.txt | grep GTKNoCSDMagic | awk '{print $1}' | sort | uniq -c | sed 's/^/    Magic: /'
  grep -A30 "^@refs" /tmp/g-probe-$2.txt | sed 's/^/    /'
  state "after the probes"
  ;;
segv)
  env_session; echo "== segv $2 $(date -u +%FT%TZ)"
  dash_launch gedit gedit; pkill -x gedit; sleep 2
  state "before"
  cp=$(pgrep -x compiz | head -1); mark "kill -SEGV $cp"; kill -SEGV $cp
  for i in $(seq 20); do sleep 1; ps -eo pid,ppid,etimes,args | grep -E "[c]ompiz|[l]ibgtk-nocsd" | sed "s/^/    t+$i: /"; done | sort -u | head -20
  sleep 10; env_session; state "after the restart"
  echo "    unity7.service: $(systemctl --user show unity7.service -p NRestarts -p ActiveState | xargs)"
  journalctl --user -b --no-pager -q -u unity7.service --since "-2min" | grep -E "Main process exited|Scheduled restart|Started|core-dump|SEGV|already has a window manager" | sed 's/^/    journal: /' | tail -8
  dash_launch gedit gedit; pkill -x gedit
  ;;
esac
