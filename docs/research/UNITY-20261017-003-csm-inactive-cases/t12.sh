#!/bin/bash
# t12.sh STEP - UNITY-20261017-003 part 2, tests of cinnamon-session +unity12 on target2 (as mike over ssh).
# Ordinary use and passive observation only:
# - bpftrace uprobes on the session manager (no -p, -B line), on the functions that are not inlined;
# - dbus-monitor for the shell's dialog (Open/Close) and logind's PowerOff/Reboot;
# - the journal, with cinnamon-session started with --debug (a user drop-in made by `setup`);
# - ordinary clients (inhibit-hold.py, dbus-refuse.py, xsmp-refuse).
# Files in ~/p1/u12, copied beforehand: the +unity12 debs, cinnamon-session-binary.unstripped (eu-unstrip of the
# built binary and its dbgsym; the same .text), inhibit-hold.py, dbus-refuse.py, xsmp-refuse.c.
#
#   setup                 install the +unity12 debs over the live stack, the unstripped binary, the --debug drop-in,
#                         the tools; then a cold cycle is made from outside
#   run                   one case, set by the environment:
#     METHOD   RequestShutdown | RequestReboot (org.gnome.SessionManager, the no-dialog requests) |
#              UnityShutdown | UnityReboot | UnityLogout (com.canonical.Unity.Session.*, Unity's own, which ask
#              csm for a dialog) | Logout0 | Logout1
#     MODE     away (dm-tool switch-to-greeter: light-locker locks, the session is inactive) |
#              ulock (light-locker stopped, `loginctl lock-session`: Unity's own lock, the session stays active) | fg
#     INHIBIT  none | logout (an application's logout inhibitor, held 900 s) | suspend (a suspend inhibitor: csm then
#              holds its own logind lock, T8)
#     SIGTERM  seconds after the request at which unity-session.service's main process (cinnamon-session) gets SIGTERM
#              (systemctl --user kill --kill-whom=main), T10; unset: none
#     REFUSE   none | dbus (dbus-refuse.py: EndSessionResponse(false) after 2 s)
#     BLOCK    0 | 1 (a root-held logind block inhibitor on shutdown: logind would ask, and the guest stays up)
#     WAIT     seconds to watch before the return (default 50)
#     BACK     unlock (loginctl activate, then unlock-session) | none
#   look                  the session manager's state now
set -u
P=~/p1/u12
BIN=/usr/lib/x86_64-linux-gnu/cinnamon-session/cinnamon-session-binary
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
up() { cut -d' ' -f1 /proc/uptime; }
mark() { echo "  [$(up) s since boot, $(date -u +%T.%2N)Z] $1"; }
state() { echo "Active $(loginctl show-session "$SID" -p Active --value) LockedHint $(loginctl show-session "$SID" -p LockedHint --value)"; }
inhibitors() {
  local p
  for p in $(gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.GetInhibitors 2>/dev/null | grep -oE "/org/gnome/SessionManager/Inhibitor[0-9]+"); do
    echo "    $p: $(gdbus call --session -d org.gnome.SessionManager -o $p -m org.gnome.SessionManager.Inhibitor.GetAppId 2>/dev/null) $(gdbus call --session -d org.gnome.SessionManager -o $p -m org.gnome.SessionManager.Inhibitor.GetReason 2>/dev/null)"
  done
}
look() {
  mark "$1: $(state); cinnamon-session $CS $(kill -0 $CS 2>/dev/null && echo running || echo gone)"
  kill -0 $CS 2>/dev/null || return 0
  echo "    IsSessionRunning: $(gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.IsSessionRunning 2>&1)"
  echo "    inhibitors:"; inhibitors
  echo "    dialog processes: $(pgrep -a -u "$(id -u)" -x cinnamon-sessio | grep -v -- '--session=unity' | cut -c1-80 | xargs echo)"
  echo "    shell dialog windows: $(xdotool search --name '^SessionManager$' 2>/dev/null | xargs echo)"
}
trace_start() {
  sudo nohup bpftrace -B line -e "
uprobe:$BIN:_on_query_end_session_timeout /pid == $CS/ { printf(\"%llu query timeout\n\", nsecs); }
uprobe:$BIN:on_presence_settled /pid == $CS/ { printf(\"%llu settled\n\", nsecs); }
uprobe:$BIN:on_system_presence_changed /pid == $CS/ { printf(\"%llu presence notify\n\", nsecs); }
uprobe:$BIN:on_shell_dialog_owner_changed /pid == $CS/ { printf(\"%llu shell owner changed\n\", nsecs); }
uprobe:$BIN:last_client_gone /pid == $CS/ { printf(\"%llu last client gone\n\", nsecs); }
uprobe:$BIN:csm_systemd_attempt_restart /pid == $CS/ { printf(\"%llu attempt restart\n\", nsecs); }
uprobe:$BIN:csm_systemd_attempt_stop /pid == $CS/ { printf(\"%llu attempt stop\n\", nsecs); }
" > /tmp/t12-$TAG.trace 2>&1 < /dev/null &
  for i in $(seq 60); do grep -q Attached /tmp/t12-$TAG.trace 2>/dev/null && break; sleep 0.5; done
  echo "  bpftrace: $(head -1 /tmp/t12-$TAG.trace)"
  nohup dbus-monitor --session "interface='org.gnome.SessionManager.EndSessionDialog'" > /tmp/t12-$TAG.dbus 2>&1 < /dev/null &
  sudo nohup dbus-monitor --system "interface='org.freedesktop.login1.Manager',member='PowerOff'" "interface='org.freedesktop.login1.Manager',member='Reboot'" "interface='org.freedesktop.login1.Manager',member='CanPowerOff'" "interface='org.freedesktop.login1.Manager',member='CanReboot'" > /tmp/t12-$TAG.sysdbus 2>&1 < /dev/null &
  sleep 1
}
trace_stop() {
  for p in $(pgrep -x bpftrace); do sudo kill -INT $p; done
  for p in $(pgrep -x dbus-monitor); do sudo kill $p; done; sleep 2
  echo "-- trace (s since boot)"
  grep -v Attached /tmp/t12-$TAG.trace | awk '$1 ~ /^[0-9]+$/ { $1 = sprintf("%.2f", $1 / 1e9) } { print "  " $0 }'
  echo "-- the shell's dialog on the session bus"
  grep -E "member=(Open|Close)|member=(Canceled|Confirmed|Closed)" /tmp/t12-$TAG.dbus | sed -E 's/^.*(member=[A-Za-z]+).*$/  \1/' | uniq -c
  echo "-- logind calls on the system bus"
  grep -E "member=(PowerOff|Reboot|CanPowerOff|CanReboot)" /tmp/t12-$TAG.sysdbus | sed -E 's/^.*(member=[A-Za-z]+).*$/  \1/' | uniq -c
}
journal() {
  echo "-- journal, cinnamon-session (warnings, messages and the end-session debug lines)"
  journalctl --user -b --no-pager -q -o short-monotonic --since "@$T0" -t cinnamon-session \
    | grep -E "Cancelling the|cancelled the|Every client left|requested by|the user is|deferring|deciding the end-session|unattended|nobody is in front|Failed to open|query end session|ending phase|Response from end session|shell's end-session" \
    | sed 's/^/  /' | tail -60
}
request() {
  case $METHOD in
    RequestShutdown|RequestReboot) gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.$METHOD ;;
    UnityShutdown|UnityReboot|UnityLogout) gdbus call --session -d com.canonical.Unity -o /com/canonical/Unity/Session -m com.canonical.Unity.Session.${METHOD#Unity} ;;
    Logout0) gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.Logout 0 ;;
    Logout1) gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.Logout 1 ;;
  esac 2>&1 | sed 's/^/  request: /'
}
go_away() {
  case $MODE in
    away) dm-tool switch-to-greeter; sleep 5; mark "switched to the greeter; $(state)" ;;
    ulock) sudo loginctl lock-session "$SID"; sleep 4; mark "locked (Unity's lock); $(state)" ;;
    fg) : ;;
  esac
}
come_back() {
  [ "$BACK" = none ] && return 0
  case $MODE in
    away) sudo loginctl activate "$SID"; sleep 2; mark "activated; $(state)"; sudo loginctl unlock-session "$SID"; sleep 4; mark "unlocked; $(state)" ;;
    ulock) sudo loginctl unlock-session "$SID"; sleep 4; mark "unlocked; $(state)" ;;
    fg) : ;;
  esac
}

case $1 in
setup)
  echo "== setup $(date -u +%FT%TZ), boot $(uptime -s)"
  sudo dpkg -i $P/cinnamon-session_6.4.2-1+unity12_amd64.deb $P/cinnamon-session-common_6.4.2-1+unity12_all.deb > /tmp/u12-dpkg.log 2>&1; echo "  dpkg -i rc=$?"
  sha256sum $P/*.deb | sed 's/^/  /'
  dpkg-query -W cinnamon-session cinnamon-session-common | sed 's/^/  /'; dpkg -V cinnamon-session cinnamon-session-common; echo "  dpkg -V rc=$?"
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -o DPkg::Lock::Timeout=600 -y -q bpftrace xterm libsm-dev gcc x11-utils xdotool python3-gi > /tmp/u12-inst.log 2>&1; echo "  tools rc=$?"
  gcc -O2 -Wall -o $P/xsmp-refuse $P/xsmp-refuse.c $(pkg-config --cflags --libs sm ice) 2>&1 | sed 's/^/  cc: /'
  echo "  installed binary sha256 $(sha256sum < $BIN | cut -c1-16)"
  sudo cp -p $BIN $BIN.orig && sudo install -m755 $P/cinnamon-session-binary.unstripped $BIN
  echo "  unstripped in place: sha256 $(sha256sum < $BIN | cut -c1-16)"
  mkdir -p ~/.config/systemd/user/unity-session.service.d
  printf '%s\n' '[Service]' 'ExecStart=' 'ExecStart=/usr/bin/cinnamon-session --session=unity --debug' > ~/.config/systemd/user/unity-session.service.d/t12-debug.conf
  echo "  drop-in: $(cat ~/.config/systemd/user/unity-session.service.d/t12-debug.conf | xargs)"
  ;;
run)
  METHOD=${METHOD:-RequestShutdown}; MODE=${MODE:-away}; INHIBIT=${INHIBIT:-none}; REFUSE=${REFUSE:-none}
  BLOCK=${BLOCK:-0}; WAIT=${WAIT:-50}; BACK=${BACK:-unlock}
  session_env; CS=$(cs_pid); SID=$(loginctl show-user "$USER" -p Display --value); T0=$(date +%s)
  TAG=$METHOD-$MODE-$(date -u +%H%M%S)
  echo "== $METHOD MODE=$MODE INHIBIT=$INHIBIT REFUSE=$REFUSE BLOCK=$BLOCK WAIT=$WAIT BACK=$BACK at $(date -u +%FT%TZ), boot $(uptime -s)"
  echo "  $(dpkg-query -W -f='cinnamon-session ${Version}' cinnamon-session); pid $CS, age $(ps -o etimes= -p $CS | tr -d ' ') s; binary sha256 $(sha256sum < $BIN | cut -c1-16); $(state)"
  echo "  sessions: $(loginctl list-sessions --no-legend | awk '{print $1":"$3":"$4}' | xargs)"
  trace_start
  HELPERS=
  [ "$INHIBIT" = logout ] && { nohup /usr/bin/python3 $P/inhibit-hold.py 900 1 > /tmp/t12-inh-$TAG.txt 2>&1 < /dev/null & HELPERS="$HELPERS $!"; sleep 2; echo "  inhibit-hold: $(head -1 /tmp/t12-inh-$TAG.txt)"; }
  [ "$INHIBIT" = suspend ] && { nohup /usr/bin/python3 $P/inhibit-hold.py 900 4 > /tmp/t12-inh-$TAG.txt 2>&1 < /dev/null & HELPERS="$HELPERS $!"; sleep 2; echo "  inhibit-hold: $(head -1 /tmp/t12-inh-$TAG.txt)"; echo "  logind locks of cinnamon-session: $(systemd-inhibit --list --no-legend 2>/dev/null | grep cinnamon-sessio | awk '{print $NF}' | xargs echo)"; }
  [ "$REFUSE" = dbus ] && { nohup /usr/bin/python3 $P/dbus-refuse.py 2 > /tmp/t12-ref-$TAG.txt 2>&1 < /dev/null & HELPERS="$HELPERS $!"; sleep 2; echo "  dbus-refuse: $(head -1 /tmp/t12-ref-$TAG.txt)"; }
  if [ "$BLOCK" = 1 ]; then
    sudo nohup systemd-inhibit --what=shutdown --mode=block --who=t12 --why="UNITY-20261017-003: no guest power-off" sleep 900 > /dev/null 2>&1 < /dev/null &
    sleep 1; echo "  logind block inhibitors held by t12: $(systemd-inhibit --list --no-legend 2>/dev/null | grep -c t12)"
  fi
  [ "$MODE" = ulock ] && { for p in $(pgrep -x light-locker); do kill $p; done; sleep 1; echo "  light-locker running: $(pgrep -x light-locker | xargs echo)"; }
  go_away
  mark "$METHOD"; request
  if [ -n "${SIGTERM:-}" ]; then
    sleep $SIGTERM
    echo "  unity-session.service MainPID $(systemctl --user show -p MainPID --value unity-session.service), cinnamon-session $CS"
    mark "SIGTERM to unity-session.service's main process"; systemctl --user kill --kill-whom=main -s TERM unity-session.service
  fi
  for i in $(seq $((WAIT / 10))); do sleep 10; kill -0 $CS 2>/dev/null || { mark "cinnamon-session gone"; break; }; done
  look "after $WAIT s"
  come_back
  look "after the return"
  sleep 5; look "5 s later"
  trace_stop
  journal
  for p in $(pgrep -x systemd-inhibit); do sudo kill $p; done
  for p in $HELPERS; do kill $p 2>/dev/null; done
  ;;
look)
  session_env; CS=$(cs_pid); SID=$(loginctl show-user "$USER" -p Display --value); look now ;;
esac
