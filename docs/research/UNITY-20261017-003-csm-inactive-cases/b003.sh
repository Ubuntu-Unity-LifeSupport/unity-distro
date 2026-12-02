#!/bin/bash
# b003.sh STEP [MODE] [ARG] - UNITY-20261017-003 on target2 (as mike over ssh): the end-session cases that +unity8's
# inactive-session grace does not cover. Ordinary use and passive observation only: bpftrace uprobes on the session
# manager (no -p, -B line), and ordinary clients (xsmp-refuse, inhibit-hold.py). Files in ~/b003, copied
# beforehand: unity-distro.asc, unity-distro.sources, cinnamon-session-binary.unstripped (eu-unstrip of the +unity8
# binary and its dbgsym: the same .text, with symbols), xsmp-refuse.c, inhibit-hold.py.
#   setup:              confirm the Clean-2 restore inside; the live archive and full-upgrade; bpftrace, xterm,
#                       libsm-dev, gcc; xsmp-refuse built; the unstripped binary put in place of the installed one
#   shutdown MODE:      org.gnome.SessionManager.RequestShutdown (the no-prompt power-off); compiz is the silent
#                       client when MODE=away. Runs for real: if the session goes on, the guest powers off
#   reboot MODE:        RequestReboot, with a root-held logind block inhibitor (what=shutdown), so a reboot stops at
#                       logind's refusal instead of rebooting the guest
#   refuse MODE KIND S [S2]: a client that does not agree to the end-session query at once, then Logout(1):
#                       done-false S (xsmp-refuse: SaveYourselfDone(False) after S s), interact S S2 (xsmp-refuse:
#                       InteractRequest after S s, holds the granted interaction S2 s), dbus S (dbus-refuse.py:
#                       EndSessionResponse(False) after S s)
#   inhibit MODE:       inhibit-hold.py holds an application's logout inhibitor, then Logout(1)
# MODE is away (dm-tool switch-to-greeter first, the session inactive) or fg (the session in front). In away mode the
# session is watched for 120 s, then activated again as after an unlock (loginctl activate) and looked at for 15 s:
# the session manager's state, its dialog processes and the windows on :0. A screenshot is taken from outside.
set -u
B=~/b003
BIN=/usr/lib/x86_64-linux-gnu/cinnamon-session/cinnamon-session-binary
uu_running() {
  for p in $(pgrep -x unattended-upgr); do
    tr '\0' ' ' < /proc/$p/cmdline 2>/dev/null | grep -q -e '/unattended-upgrade ' -e '/unattended-upgrade$' && return 0
  done
  return 1
}
wait_apt() {
  for i in $(seq 120); do
    uu_running || sudo fuser /var/lib/dpkg/lock-frontend /var/lib/dpkg/lock > /dev/null 2>&1 || return 0
    sleep 5
  done
}
cs_pid() {
  for p in $(pgrep -x -u "$(id -u)" cinnamon-sessio); do
    tr '\0' ' ' < /proc/$p/cmdline | grep -q -- '--session=unity' && { echo $p; return; }
  done
}
session_env() {
  local cp; cp=$(pgrep -x compiz | head -1)
  export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR|SESSION_MANAGER|XDG_SEAT_PATH|XDG_SESSION_PATH)=')
  [ -n "${XDG_SEAT_PATH:-}" ] || export XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0
}
trace_start() {
  local cs=$1 t=$2
  sudo nohup bpftrace -B line -e "
uprobe:$BIN:_on_query_end_session_timeout /pid == $cs/ { printf(\"%llu _on_query_end_session_timeout\n\", nsecs); }
uprobe:$BIN:end_session_or_report_inhibitors /pid == $cs/ { printf(\"%llu end_session_or_report_inhibitors\n\", nsecs); }
uprobe:$BIN:end_phase /pid == $cs/ { printf(\"%llu end_phase\n\", nsecs); }
uprobe:$BIN:cancel_end_session /pid == $cs/ { printf(\"%llu cancel_end_session\n\", nsecs); }
uprobe:$BIN:xsmp_query_end_session /pid == $cs/ { printf(\"%llu xsmp_query_end_session client=%p\n\", nsecs, arg0); }
uprobe:$BIN:csm_systemd_attempt_restart /pid == $cs/ { printf(\"%llu csm_systemd_attempt_restart\n\", nsecs); }
uprobe:$BIN:csm_systemd_attempt_stop /pid == $cs/ { printf(\"%llu csm_systemd_attempt_stop\n\", nsecs); }
" > /tmp/b003-$t.trace 2>&1 < /dev/null &
  for i in $(seq 60); do grep -q Attached /tmp/b003-$t.trace 2>/dev/null && break; sleep 0.5; done
  echo "  bpftrace: $(head -1 /tmp/b003-$t.trace)"
}
trace_stop() {
  for p in $(pgrep -x bpftrace); do sudo kill -INT $p; done; sleep 2
  echo "-- trace ($1), s since boot"
  # nsecs is CLOCK_MONOTONIC, the same clock as /proc/uptime
  grep -v Attached /tmp/b003-$1.trace | awk '$1 ~ /^[0-9]+$/ { $1 = sprintf("%.2f", $1 / 1e9) } { print "  " $0 }'
}
mark() { echo "  [$(cut -d' ' -f1 /proc/uptime) s since boot] $1"; }
active() { loginctl show-session "$SID" -p Active --value 2>&1; }
inhibitors() {
  local p
  for p in $(gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.GetInhibitors 2>/dev/null | grep -oE "/org/gnome/SessionManager/Inhibitor[0-9]+"); do
    echo "    $p: $(gdbus call --session -d org.gnome.SessionManager -o $p -m org.gnome.SessionManager.Inhibitor.GetAppId 2>/dev/null) $(gdbus call --session -d org.gnome.SessionManager -o $p -m org.gnome.SessionManager.Inhibitor.GetReason 2>/dev/null) flags $(gdbus call --session -d org.gnome.SessionManager -o $p -m org.gnome.SessionManager.Inhibitor.GetFlags 2>/dev/null)"
  done
}
look() {   # the session manager, its dialogs and the windows on :0
  mark "$1: session active $(active); cinnamon-session $CS $(kill -0 $CS 2>/dev/null && echo running || echo gone)"
  kill -0 $CS 2>/dev/null || return 0
  echo "    IsSessionRunning: $(gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.IsSessionRunning 2>&1)"
  echo "    inhibitors:"; inhibitors
  echo "    dialog processes: $(pgrep -a -u "$(id -u)" -f '[c]innamon-session-quit' | cut -c1-100 | xargs echo)"
  echo "    windows on $DISPLAY (named):"
  timeout 5 xwininfo -root -tree 2>/dev/null | grep -E '^\s+0x[0-9a-f]+ "' | grep -v -E '"(compiz|unity-panel|unity-launcher|Desktop|nautilus-desktop|DesktopWindow|unity-dash|Hud|launcher)' | grep -E ' [0-9]+x[0-9]+\+' | awk '{ m = match($0, /"[^"]*"/); n = substr($0, m, RLENGTH); g = $0; sub(/.*\) +/, "", g); print "      " n " " g }' | sort -u | head -15
}
start_case() {
  session_env; CS=$(cs_pid); SID=$(loginctl show-user "$USER" -p Display --value)
  tag=$1-$MODE-$(date -u +%H%M%S)
  echo "== $1 $MODE at $(date -u +%FT%TZ), boot $(uptime -s); $(dpkg-query -W -f='cinnamon-session ${Version}' cinnamon-session); pid $CS; binary sha256 $(sha256sum < $BIN | cut -c1-16)"
  trace_start $CS $tag
}
switch_away() {
  [ "$MODE" = away ] || return 0
  dm-tool switch-to-greeter; sleep 5
  mark "switched to the greeter; session active $(active)"
}
watch_and_return() {   # $1 seconds
  local i
  for i in $(seq $(($1 / 10))); do
    sleep 10; kill -0 $CS 2>/dev/null || { mark "cinnamon-session gone"; break; }
    [ $((i % 3)) = 0 ] && mark "+$((i * 10)) s: session active $(active), running"
  done
  look "after the wait"
  if [ "$MODE" = away ] && kill -0 $CS 2>/dev/null; then
    sudo loginctl activate "$SID"; sleep 15
    look "15 s after loginctl activate"
  fi
}
journal() {
  echo "-- journal (cinnamon-session, lightdm, logind)"
  journalctl -b --no-pager -q -o short-monotonic --since "-6min" | grep -E "cinnamon-session|csm|systemd-logind|ShutdownCancel|dialog" | grep -v -E "pam_unix|New session|Removed session" | sed 's/^/  /' | tail -25
}

MODE=${2:-away}
case $1 in
setup)
  echo "== restore, checked inside at $(date -u +%FT%TZ), boot $(uptime -s)"
  ls -d ~/.dirty 2>&1 | sed 's/^/  /'; echo "  sources.list.d: $(ls /etc/apt/sources.list.d/ | xargs)"
  touch ~/.dirty
  sudo install -m644 $B/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
  sudo install -m644 $B/unity-distro.sources /etc/apt/sources.list.d/unity-distro.sources
  wait_apt; sudo apt-get update -q > /tmp/upd.log 2>&1; echo "  update rc=$?"
  grep -hE "^Date" /var/lib/apt/lists/192.168.56.10*_InRelease | sed 's/^/  /'
  wait_apt; sudo DEBIAN_FRONTEND=noninteractive apt-get full-upgrade -y -q > /tmp/fu.log 2>&1; echo "  full-upgrade rc=$?"
  wait_apt; sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q bpftrace xterm libsm-dev gcc x11-utils > /tmp/inst.log 2>&1; echo "  install rc=$?"
  dpkg-query -W cinnamon-session cinnamon-session-common libsm6 libice6 unity-session compiz-core | sed 's/^/  /'
  gcc -O2 -Wall -o $B/xsmp-refuse $B/xsmp-refuse.c $(pkg-config --cflags --libs sm ice) 2>&1 | sed 's/^/  cc: /'; echo "  xsmp-refuse built: $([ -x $B/xsmp-refuse ] && echo yes || echo no)"
  echo "  installed binary sha256 $(sha256sum < $BIN | cut -c1-16)"
  sudo cp -p $BIN $BIN.orig && sudo install -m755 $B/cinnamon-session-binary.unstripped $BIN
  echo "  unstripped in place: sha256 $(sha256sum < $BIN | cut -c1-16)"
  ;;
shutdown|reboot)
  start_case $1
  if [ $1 = reboot ]; then
    sudo nohup systemd-inhibit --what=shutdown --mode=block --who=b003 --why="UNITY-20261017-003: no guest reboot" sleep 900 > /dev/null 2>&1 < /dev/null &
    sleep 1; echo "  logind block inhibitors: $(systemd-inhibit --list --no-legend 2>/dev/null | grep -c b003)"
  fi
  switch_away
  m=RequestShutdown; [ $1 = reboot ] && m=RequestReboot
  mark "$m"
  gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.$m 2>&1 | sed 's/^/  gdbus: /'
  watch_and_return 120
  trace_stop $tag; journal
  ;;
refuse)
  # ARG: done-false SECONDS | interact SECONDS SECONDS2 (xsmp-refuse) | dbus SECONDS (dbus-refuse.py)
  start_case refuse
  if [ "${3:-}" = dbus ]; then
    nohup /usr/bin/python3 $B/dbus-refuse.py ${4:-0} > /tmp/b003-refuse-$tag.txt 2>&1 < /dev/null &
  else
    nohup $B/xsmp-refuse ${3:-done-false} ${4:-0} ${5:-300} > /tmp/b003-refuse-$tag.txt 2>&1 < /dev/null &
  fi
  sleep 3; echo "  client: ${3:-done-false} ${4:-0} ${5:-}: $(head -1 /tmp/b003-refuse-$tag.txt)"
  switch_away
  mark "Logout(1)"
  gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.Logout 1 2>&1 | sed 's/^/  gdbus: /'
  watch_and_return 120
  trace_stop $tag
  echo "-- client"; sed 's/^/  /' /tmp/b003-refuse-$tag.txt
  journal
  ;;
inhibit)
  start_case inhibit
  nohup /usr/bin/python3 $B/inhibit-hold.py 900 > /tmp/b003-inhibit-$tag.txt 2>&1 < /dev/null &
  sleep 3; echo "  inhibit-hold: $(head -1 /tmp/b003-inhibit-$tag.txt)"; inhibitors
  switch_away
  mark "Logout(1)"
  gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.Logout 1 2>&1 | sed 's/^/  gdbus: /'
  watch_and_return 120
  trace_stop $tag
  echo "-- inhibit-hold"; sed 's/^/  /' /tmp/b003-inhibit-$tag.txt
  journal
  ;;
esac
