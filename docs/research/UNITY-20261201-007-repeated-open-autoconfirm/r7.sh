#!/bin/bash
# r7.sh STEP - UNITY-20261201-007/-006 (reproduction on the live stack; derived from UNITY-20261129-001's p1test.sh) on target2, as mike over ssh. Ordinary use
# only: requests on the user's bus, SIGTERM to the session manager, loginctl, and ordinary XSMP/D-Bus clients
# (xsmp-slow, xsmp-late-end, inhibit-hold.py). Files in ~/p1: unity-distro.asc/.sources, the +unity9 debs,
# xsmp-slow.c, xsmp-late-end.c, inhibit-hold.py. Each test step ends the session; run one per cold boot.
#   setup                live archive, full-upgrade, then dpkg -i of the +unity9 debs; build the clients
#   p1                   switched away, Logout(1): time to the end (+unity8: about 62 s)
#   p2                   xsmp-slow 35 45 (answers after the grace), switched away, Logout(1)
#   p3                   app inhibitor, switched away, Logout(1); return 40 s later (after the grace, before the drop)
#   p4                   lockdown disable-log-out=true, SIGTERM to the main process only in RUNNING
#   p5                   app inhibitor, switched away, Logout(1); SIGTERM to main 10 s into the grace
#   p6                   the same, `loginctl terminate-session` 10 s into the grace
#   p7                   foreground: xsmp-late-end late 25 + app inhibitor; Logout(1) (Unity's dialog); SIGTERM to
#                        main; then the dialog interface's IgnoreInhibitors, Cancel, Restart
#   p8                   foreground: xsmp-late-end late 25 + xsmp-late-end interact 1; Logout(1); SIGTERM to main;
#                        then SIGUSR1 to the interacting client (InteractDone(cancel=True))
#   p9                   foreground: xsmp-late-end late 25; Logout(1); SIGTERM to main, then terminate-session
#   p10                  foreground: xsmp-late-end late 20; Logout(1); SIGTERM to main 3 s into END_SESSION
#   p13                  switched away, no request; SIGTERM to main in RUNNING (compiz silent, X stays)
set -u
P=~/p1
BIN=/usr/lib/x86_64-linux-gnu/cinnamon-session/cinnamon-session-binary
wait_apt() { for i in $(seq 120); do sudo fuser /var/lib/dpkg/lock-frontend /var/lib/dpkg/lock > /dev/null 2>&1 || return 0; sleep 5; done; }
cs_pid() { for p in $(pgrep -x -u "$(id -u)" cinnamon-sessio); do tr '\0' ' ' < /proc/$p/cmdline | grep -q -- '--session=unity' && { echo $p; return; }; done; }
session_env() {
  local cp; cp=$(pgrep -x compiz | head -1)
  export $(tr '\0' '\n' < /proc/$cp/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR|SESSION_MANAGER)=')
  export XDG_SEAT_PATH=/org/freedesktop/DisplayManager/Seat0
}
up() { cut -d' ' -f1 /proc/uptime; }
mark() { echo "  [$(up) s] $1"; }
alive() { kill -0 $CS 2>/dev/null; }
sm_state() {
  if alive; then echo "alive; name owner $(gdbus call --session -d org.freedesktop.DBus -o /org/freedesktop/DBus -m org.freedesktop.DBus.GetNameOwner org.gnome.SessionManager 2>&1 | tr -d '(),'"'"' '); IsSessionRunning $(gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.IsSessionRunning 2>&1)"; else echo "gone"; fi
}
main_term() {
  local mp; mp=$(systemctl --user show -p MainPID --value unity-session.service)
  echo "  unity-session.service MainPID $mp, session manager $CS: $([ "$mp" = "$CS" ] && echo same || echo DIFFERENT)"
  systemctl --user kill --kill-whom=main -s TERM unity-session.service
  mark "SIGTERM to main"
}
away() { dm-tool switch-to-greeter; sleep 5; mark "switched away; session active $(loginctl show-session $SID -p Active --value)"; }
logout1() { gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.Logout 1 > /dev/null 2>&1; mark "Logout(1)"; T0=$(up); }
wait_end() {   # $1 max s
  for i in $(seq $(($1 * 4))); do alive || break; sleep 0.25; done
  mark "session manager $(alive && echo STILL ALIVE || echo gone) ($(awk -v a=$(up) -v b=$T0 'BEGIN{printf "%.1f", a-b}') s after the reference point)"
}
journal() {
  echo "-- journal (session manager, since the start of the step)"
  journalctl -b --no-pager -q -o short-monotonic --since "@$START" | grep -E "cinnamon-session|csm|logind|systemd-logind|PowerOff|Reboot" | grep -v -E "sudo\[|pam_unix|PyGIDepr|unix_signal_add" | sed 's/^/  /' | tail -30
}
dlg() { gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.cinnamon.SessionManager.EndSessionDialog.$1 2>&1 | sed "s/^/  dialog.$1: /"; }
start() {
  session_env; CS=$(cs_pid); SID=$(loginctl show-user "$USER" -p Display --value); START=$(date +%s); T0=$(up)
  echo "== $1 at $(date -u +%FT%TZ), boot $(uptime -s); $(dpkg-query -W -f='${Version}' cinnamon-session); session manager $CS; session $SID"
}
case $1 in
setup8)   # the published stack only (cinnamon-session +unity8 from the live archive), for comparison runs
  echo "== setup8 at $(date -u +%FT%TZ), boot $(uptime -s)"; ls -d ~/.dirty 2>&1 | sed 's/^/  /'; touch ~/.dirty
  sudo install -m644 $P/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
  sudo install -m644 $P/unity-distro.sources /etc/apt/sources.list.d/unity-distro.sources
  wait_apt; sudo apt-get update -q > $P/upd.log 2>&1; echo "  update rc=$?"
  grep -hE "^Date" /var/lib/apt/lists/192.168.56.10*_InRelease | sed 's/^/  /'
  wait_apt; sudo DEBIAN_FRONTEND=noninteractive apt-get full-upgrade -y -q > $P/fu.log 2>&1; echo "  full-upgrade rc=$?"
  dpkg-query -W cinnamon-session cinnamon-session-common unity compiz-core unity-settings-daemon | sed 's/^/  /'
  ;;
install9)   # the final +unity9 debs over the live stack
  sha256sum $P/*.deb | cut -c1-16,65- | sed 's/^/  /'
  wait_apt; sudo dpkg -i $P/cinnamon-session_*.deb $P/cinnamon-session-common_*.deb > $P/dpkg.log 2>&1; echo "  dpkg -i rc=$?"
  dpkg-query -W cinnamon-session cinnamon-session-common | sed 's/^/  /'
  dpkg -V cinnamon-session cinnamon-session-common; echo "  dpkg -V rc=$?"
  wait_apt; sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q libsm-dev gcc > $P/inst.log 2>&1; echo "  install rc=$?"
  for c in xsmp-slow xsmp-late-end; do gcc -O2 -Wall -o $P/$c $P/$c.c $(pkg-config --cflags --libs sm ice) 2>&1 | sed "s/^/  cc $c: /"; done
  ;;
setup)
  echo "== setup at $(date -u +%FT%TZ), boot $(uptime -s)"; ls -d ~/.dirty 2>&1 | sed 's/^/  /'; touch ~/.dirty
  sudo install -m644 $P/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
  sudo install -m644 $P/unity-distro.sources /etc/apt/sources.list.d/unity-distro.sources
  wait_apt; sudo apt-get update -q > $P/upd.log 2>&1; echo "  update rc=$?"
  grep -hE "^Date" /var/lib/apt/lists/192.168.56.10*_InRelease | sed 's/^/  /'
  wait_apt; sudo DEBIAN_FRONTEND=noninteractive apt-get full-upgrade -y -q > $P/fu.log 2>&1; echo "  full-upgrade rc=$?"
  wait_apt; sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q libsm-dev gcc > $P/inst.log 2>&1; echo "  install rc=$?"
  sha256sum $P/*.deb | cut -c1-16,65- | sed 's/^/  /'
  wait_apt; sudo dpkg -i $P/cinnamon-session_*.deb $P/cinnamon-session-common_*.deb > $P/dpkg.log 2>&1; echo "  dpkg -i rc=$?"
  dpkg-query -W cinnamon-session cinnamon-session-common unity compiz-core unity-settings-daemon | sed 's/^/  /'
  dpkg -V cinnamon-session cinnamon-session-common; echo "  dpkg -V rc=$?"
  for c in xsmp-slow xsmp-late-end; do gcc -O2 -Wall -o $P/$c $P/$c.c $(pkg-config --cflags --libs sm ice) 2>&1 | sed "s/^/  cc $c: /"; done
  ls $P | sed 's/^/  /' | xargs
  ;;
p1)
  start p1; away; logout1; wait_end 90; journal ;;
p2)
  start p2
  nohup $P/xsmp-slow 35 45 > $P/p2-slow.txt 2>&1 < /dev/null &
  sleep 2; away; logout1; wait_end 90
  echo "-- xsmp-slow"; sed 's/^/  /' $P/p2-slow.txt; journal ;;
p3)
  start p3
  nohup /usr/bin/python3 $P/inhibit-hold.py 900 > $P/p3-ih.txt 2>&1 < /dev/null &
  sleep 3; away; logout1
  # no call to the session manager before the return: its synchronous Open of Unity's dialog blocks it
  sleep ${2:-35}; sudo loginctl activate "$SID"; sleep 2; sudo loginctl unlock-session "$SID"; mark "returned (activate, unlock) ${2:-35} s after Logout(1)"
  sleep 8; mark "8 s after the return: $(sm_state)"
  echo "  (a screenshot is taken from builder now; then confirm in Unity's dialog with the keyboard and run 'p1test.sh after')"
  ;;
after)
  start after; mark "$(sm_state)"; journal ;;
p4)
  start p4
  gsettings set org.cinnamon.desktop.lockdown disable-log-out true
  echo "  disable-log-out: $(gsettings get org.cinnamon.desktop.lockdown disable-log-out)"
  main_term; wait_end 60
  gsettings reset org.cinnamon.desktop.lockdown disable-log-out
  journal ;;
p5)
  start p5
  nohup /usr/bin/python3 $P/inhibit-hold.py 900 > $P/p5-ih.txt 2>&1 < /dev/null &
  sleep 3; away; logout1; sleep 10; T0=$(up); main_term; wait_end 60; journal ;;
p6)
  start p6
  nohup /usr/bin/python3 $P/inhibit-hold.py 900 > $P/p6-ih.txt 2>&1 < /dev/null &
  sleep 3; away; logout1; sleep 10; T0=$(up)
  sudo loginctl terminate-session "$SID"; mark "loginctl terminate-session $SID"
  wait_end 60; journal ;;
p7)
  start p7
  nohup $P/xsmp-late-end late 25 > $P/p7-late.txt 2>&1 < /dev/null &
  nohup /usr/bin/python3 $P/inhibit-hold.py 900 > $P/p7-ih.txt 2>&1 < /dev/null &
  sleep 3; logout1; sleep 4; mark "Unity's dialog should be up: $(sm_state)"
  main_term; sleep 2; mark "after SIGTERM: $(sm_state)"
  dlg IgnoreInhibitors; mark "$(sm_state)"
  dlg Cancel; mark "$(sm_state)"
  dlg Restart; mark "$(sm_state)"
  wait_end 60
  echo "-- xsmp-late-end"; sed 's/^/  /' $P/p7-late.txt; journal ;;
p8)
  start p8
  nohup $P/xsmp-late-end late 25 > $P/p8-late.txt 2>&1 < /dev/null &
  nohup $P/xsmp-late-end interact 1 > $P/p8-int.txt 2>&1 < /dev/null & IP=$!
  sleep 3; logout1; sleep 4; mark "$(sm_state)"
  main_term; sleep 2; mark "after SIGTERM: $(sm_state)"
  kill -USR1 $IP; sleep 2; mark "after InteractDone(cancel=True): $(sm_state)"
  wait_end 60
  echo "-- late"; sed 's/^/  /' $P/p8-late.txt; echo "-- interact"; sed 's/^/  /' $P/p8-int.txt; journal ;;
p9)
  start p9
  nohup $P/xsmp-late-end late 25 > $P/p9-late.txt 2>&1 < /dev/null &
  sleep 3; logout1; sleep 3; main_term; sleep 2; mark "after SIGTERM: $(sm_state)"
  sudo loginctl terminate-session "$SID"; mark "terminate-session"; sleep 2; mark "$(sm_state)"
  wait_end 60
  echo "-- terminate actions in the journal: $(journalctl -b --no-pager -q --since "@$START" | grep -c 'being ended from outside')"
  echo "-- late"; sed 's/^/  /' $P/p9-late.txt; journal ;;
p10)
  start p10
  nohup $P/xsmp-late-end late 20 > $P/p10-late.txt 2>&1 < /dev/null &
  sleep 3; logout1; sleep 3; mark "in END_SESSION? $(sm_state)"; T0=$(up); main_term; wait_end 60
  echo "-- late"; sed 's/^/  /' $P/p10-late.txt; journal ;;
p13)
  start p13; away; sleep 5; T0=$(up); main_term; wait_end 60; journal ;;
fg7)   # UNITY-20261201-007 in the foreground: an app inhibitor and a client answering the end-session query 5 s late;
      # Logout(1) -> Unity's dialog with the inhibitor; the late answer re-enters and opens the dialog again. No key is sent.
  start fg7
  nohup /usr/bin/python3 $P/inhibit-hold.py 900 > $P/fg7-ih.txt 2>&1 < /dev/null &
  nohup $P/xsmp-slow 5 2 > $P/fg7-slow.txt 2>&1 < /dev/null &
  sleep 3; logout1
  for i in 1 2 3 4 5 6; do sleep 5; mark "+$((i*5)) s: $(alive && echo alive || echo gone)"; alive || break; done
  echo "-- inhibit-hold"; sed 's/^/  /' $P/fg7-ih.txt; echo "-- xsmp-slow"; sed 's/^/  /' $P/fg7-slow.txt
  echo "-- Unity (compiz) journal lines about the end-session dialog"
  journalctl -b --no-pager -q -o short-monotonic --since "@$START" | grep -E "unity.session|Open request|pending action|Dropping stale|inhibited" | sed 's/^/  /' | tail -12
  journal ;;
a1)   # +unity10 regression: foreground Logout(1), no inhibitor
  start a1; logout1; wait_end 30; journal ;;
a2)   # foreground Logout(1) with an app inhibitor: Unity's dialog; no key for 20 s; then (builder) Enter -> run 'after'
  start a2
  nohup /usr/bin/python3 $P/inhibit-hold.py 900 > $P/a2-ih.txt 2>&1 < /dev/null &
  sleep 3; logout1; sleep 20; mark "20 s, no key: $(alive && echo alive || echo gone)"; echo "  (now Enter from builder)" ;;
ind)  # Unity's own menu item: indicator-session action ARG (logout|power-off|reboot) over D-Bus, as a click does
  start ind
  [ "${2:-}" = inhibit ] && { nohup /usr/bin/python3 $P/inhibit-hold.py 900 > $P/ind-ih.txt 2>&1 < /dev/null & sleep 3; }
  gdbus call --session -d com.canonical.indicator.session -o /com/canonical/indicator/session -m org.gtk.Actions.Activate ${3:-logout} '[]' '{}' 2>&1 | sed 's/^/  gdbus: /'
  mark "indicator action ${3:-logout}${2:+ ($2)}"; sleep 3; mark "$(alive && echo alive || echo gone)"; echo "  (now keys from builder)" ;;
l0)   # external Logout(0) (asks for confirmation), no inhibitor: dialog stays 15 s; then (builder) Enter
  start l0
  gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.Logout 0 > /dev/null 2>&1; mark "Logout(0)"
  sleep 15; mark "15 s, no key: $(alive && echo alive || echo gone); IsSessionRunning $(gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.IsSessionRunning 2>&1)"; echo "  (now Enter from builder)" ;;
cc)   # cancel -> Close: an own logout (indicator), whose XSMP client asks to interact and then cancels;
      # then the dialog's state and a fresh logout request
  start cc
  nohup $P/xsmp-late-end interact 1 > $P/cc-int.txt 2>&1 < /dev/null & IP=$!
  sleep 3
  gdbus call --session -d com.canonical.indicator.session -o /com/canonical/indicator/session -m org.gtk.Actions.Activate logout '[]' '{}' > /dev/null 2>&1; mark "indicator logout"
  echo "  (builder: Enter on Log Out now, then run 'cc2 $IP')" ;;
cc2)
  start cc2; kill -USR1 ${2}; sleep 3; mark "client cancelled: $(alive && echo alive || echo gone); IsSessionRunning $(gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.IsSessionRunning 2>&1)"
  echo "-- client"; sed 's/^/  /' $P/cc-int.txt
  journalctl -b --no-pager -q -o short-monotonic --since "-2min" | grep -E "Cancelling|Close|Open request|pending action|Dropping stale|inhibited|Refreshing" | sed 's/^/  /' | tail -12
  echo "  (builder: screenshot; then 'ind - logout' and Enter: a fresh logout must work)" ;;
r1)   # regression: xsmp-slow answering inside the grace (3 s late), switched away, Logout(1)
  start r1
  nohup $P/xsmp-slow 3 45 > $P/r1-slow.txt 2>&1 < /dev/null &
  sleep 2; away; logout1; wait_end 120
  echo "-- xsmp-slow"; sed 's/^/  /' $P/r1-slow.txt; journal ;;
r2)   # regression: foreground logout
  start r2; logout1; wait_end 60; journal ;;
r3)   # regression: foreground logout with at-spi2-registryd stopped (SIGSTOP), SIGCONT after 40 s
  start r3
  a=$(pgrep -x -u "$(id -u)" at-spi2-registr | head -1); echo "  at-spi2-registryd $a"
  kill -STOP $a; logout1; sleep 40; mark "40 s: $(alive && echo alive || echo gone)"
  echo "  (screenshot from builder now)"; sleep 10
  kill -CONT $a; mark "SIGCONT"; T0=$(up); wait_end 60; journal ;;
install17)   # combined run: cinnamon-session +unity10 and unity +unity17 (rebuilt debs in ~/p1/csm and ~/p1/u17) over the live stack
  sha256sum $P/csm/*.deb $P/u17/*.deb | cut -c1-16,65- | sed 's/^/  /'
  U=""; for d in $P/u17/*.deb; do n=$(dpkg-deb -f $d Package); dpkg-query -W -f='${Status}' $n 2>/dev/null | grep -q "ok installed" && U="$U $d"; done
  wait_apt; sudo dpkg -i $P/csm/*.deb $U > $P/dpkg.log 2>&1; echo "  dpkg -i rc=$?"
  dpkg-query -W cinnamon-session cinnamon-session-common unity libunity-core-6.0-9 unity-services unity-schemas compiz-core | sed 's/^/  /'
  dpkg -V cinnamon-session cinnamon-session-common unity libunity-core-6.0-9 unity-services; echo "  dpkg -V rc=$?"
  echo "  logout-prompt: $(gsettings get org.cinnamon.SessionManager logout-prompt 2>&1)"
  wait_apt; sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q libsm-dev gcc > $P/inst.log 2>&1; echo "  install rc=$?"
  for c in xsmp-slow xsmp-late-end; do gcc -O2 -Wall -o $P/$c $P/$c.c $(pkg-config --cflags --libs sm ice) 2>&1 | sed "s/^/  cc $c: /"; done
  ;;
ver)   # what runs now: package versions and whether the running compiz/session manager map deleted (replaced) files
  start ver
  echo "  compiz $(pgrep -x compiz | head -1): $(grep -c '(deleted)' /proc/$(pgrep -x compiz | head -1)/maps) deleted mappings; session manager $CS: $(grep -c '(deleted)' /proc/$CS/maps)"
  dpkg-query -W cinnamon-session unity libunity-core-6.0-9 | sed 's/^/  /' ;;
mon)   # start a dbus-monitor on the session bus for the end-session dialog interface (Open/Close/Canceled/Closed/ConfirmedLogout...)
  session_env
  nohup dbus-monitor --session "interface='org.gnome.SessionManager.EndSessionDialog'" > $P/mon-${2:-x}.txt 2>&1 < /dev/null &
  echo "  dbus-monitor $! -> $P/mon-${2:-x}.txt" ;;
monshow)   # the member names seen so far, with sender/destination
  grep -E "^(method call|signal|method return|error)" $P/mon-${2:-x}.txt | grep -E "member=" | sed -E 's/ serial=[0-9]+//; s/^/  /' | tail -${3:-20} ;;
t8)   # own logout via com.canonical.Unity.Session.Logout (no first dialog) with an app inhibitor and a late client (5 s); no key: no auto-confirm
  start t8
  nohup /usr/bin/python3 $P/inhibit-hold.py 900 > $P/t8-ih.txt 2>&1 < /dev/null &
  nohup $P/xsmp-slow 5 2 > $P/t8-slow.txt 2>&1 < /dev/null &
  sleep 3
  gdbus call --session -d com.canonical.Unity -o /com/canonical/Unity/Session -m com.canonical.Unity.Session.Logout 2>&1 | sed 's/^/  gdbus: /'
  mark "Unity.Session.Logout"; echo "  (no key; then 't8b')" ;;
t8b)
  start t8b
  for i in 1 2 3 4 5 6; do sleep 5; mark "+$((i*5)) s: $(alive && echo alive || echo gone)"; alive || break; done
  journalctl -b --no-pager -q -o short-monotonic --since "-2min" | grep -E "unity.session|Open request|pending action|Dropping stale|inhibited|Refreshing" | sed 's/^/  /' | tail -12
  echo "  (builder: screenshot; then Enter on Log Out: logs out)" ;;
t9)   # Logout(0) with only a slow client (answers 20 s late): the dialog waits; no key for 30 s
  start t9
  nohup $P/xsmp-slow 20 2 > $P/t9-slow.txt 2>&1 < /dev/null &
  sleep 2
  gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.Logout 0 > /dev/null 2>&1; mark "Logout(0)"
  for i in 1 2 3 4 5 6; do sleep 5; mark "+$((i*5)) s: $(alive && echo alive || echo gone)"; alive || break; done
  echo "-- xsmp-slow"; sed 's/^/  /' $P/t9-slow.txt
  echo "  (builder: screenshot; then Enter on Log Out: logs out)" ;;
t10)   # own Shut Down: the indicator's power-off action with an XSMP client answering 3 s late; builder: Enter once (SHUTDOWN mode opens with Shut Down focused; Right wraps to Restart)
  start t10
  nohup $P/xsmp-slow 3 2 > $P/t10-slow.txt 2>&1 < /dev/null &
  sleep 2
  gdbus call --session -d com.canonical.indicator.session -o /com/canonical/indicator/session -m org.gtk.Actions.Activate power-off '[]' '{}' 2>&1 | sed 's/^/  gdbus: /'
  mark "indicator power-off"; echo "  (builder: screenshot, then Enter once on the focused Shut Down; the guest must power off)" ;;
t11)   # own Restart with an app inhibitor and a late client: RequestReboot; builder: Left, Enter; dialog returns; refresh only; Escape
  start t11
  nohup /usr/bin/python3 $P/inhibit-hold.py 900 > $P/t11-ih.txt 2>&1 < /dev/null &
  nohup $P/xsmp-slow 8 2 > $P/t11-slow.txt 2>&1 < /dev/null &
  sleep 3
  gdbus call --session -d com.canonical.Unity -o /com/canonical/Unity/Session -m com.canonical.Unity.Session.RequestReboot 2>&1 | sed 's/^/  gdbus: /'
  mark "RequestReboot"; echo "  (builder: screenshot, Left, Enter at once; then 't11b')" ;;
t11b)
  start t11b
  for i in 1 2 3 4; do sleep 5; mark "+$((i*5)) s: $(alive && echo alive || echo gone); IsSessionRunning $(gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.IsSessionRunning 2>&1)"; done
  journalctl -b --no-pager -q -o short-monotonic --since "-2min" | grep -E "unity.session|Open request|pending action|Dropping stale|inhibited|Refreshing|Cancelling" | sed 's/^/  /' | tail -14
  echo "  (builder: screenshot, Escape, then 't11c')" ;;
t11c)
  start t11c; sleep 3; mark "after Escape: $(sm_state)"
  journalctl -b --no-pager -q -o short-monotonic --since "-1min" | grep -E "Cancel|cancel|Close|Closed" | sed 's/^/  /' | tail -8 ;;
t12)   # external org.gnome.SessionManager.Shutdown with an app inhibitor and a late client: no poweroff without a key (30 s); builder: Right, Enter
  start t12
  nohup /usr/bin/python3 $P/inhibit-hold.py 900 > $P/t12-ih.txt 2>&1 < /dev/null &
  nohup $P/xsmp-slow 5 2 > $P/t12-slow.txt 2>&1 < /dev/null &
  sleep 3
  gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.Shutdown > /dev/null 2>&1 &
  mark "org.gnome.SessionManager.Shutdown"
  for i in 1 2 3 4 5 6; do sleep 5; mark "+$((i*5)) s: $(alive && echo alive || echo gone)"; done
  journalctl -b --no-pager -q -o short-monotonic --since "@$START" | grep -E "unity.session|Open request|pending action|inhibited|Refreshing" | sed 's/^/  /' | tail -10
  echo "  (builder: screenshot; FULL mode: Right focuses Lock, Shut Down is four Rights away; check by screenshot, then Enter)" ;;
t5n)   # non-interactive mode (suppress-logout-restart-shutdown): the indicator's logout ends the session without a dialog
  start t5n
  gsettings set com.canonical.indicator.session suppress-logout-restart-shutdown true
  echo "  suppress: $(gsettings get com.canonical.indicator.session suppress-logout-restart-shutdown)"
  gdbus call --session -d com.canonical.indicator.session -o /com/canonical/indicator/session -m org.gtk.Actions.Activate logout '[]' '{}' > /dev/null 2>&1; mark "indicator logout"; T0=$(up)
  wait_end 30; journal ;;
t5x)   # non-interactive mode: an external org.gnome.SessionManager.Logout(0) without inhibitors ends the session with no
       # dialog (Unity's Open handler, the path the setting governs); bus capture in ~/p1/mon-t5x.txt; run t5r next boot
  start t5x
  gsettings set com.canonical.indicator.session suppress-logout-restart-shutdown true
  echo "  suppress: $(gsettings get com.canonical.indicator.session suppress-logout-restart-shutdown)"
  nohup dbus-monitor --session "interface='org.gnome.SessionManager.EndSessionDialog'" > $P/mon-t5x.txt 2>&1 < /dev/null &
  sleep 1
  gdbus call --session -d org.gnome.SessionManager -o /org/gnome/SessionManager -m org.gnome.SessionManager.Logout 0 > /dev/null 2>&1 &
  mark "external Logout(0)"; T0=$(up); wait_end 30
  echo "-- bus (EndSessionDialog)"; grep -aE "^(method call|signal)" $P/mon-t5x.txt | grep -aE "member=(Open|Close|Canceled|Closed|Confirmed)" | sed -E 's/ serial=[0-9]+//; s/^/  /'
  journal ;;
t5r)   # reset the setting t5n changed (run in the next session)
  gsettings reset com.canonical.indicator.session suppress-logout-restart-shutdown; echo "  suppress: $(gsettings get com.canonical.indicator.session suppress-logout-restart-shutdown)" ;;
esac
