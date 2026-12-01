#!/bin/bash
# b003r2.sh STEP - UNITY-20261017-003 design round 2 measurements on target2 (as mike over ssh), for the Design
# Challenger's round-1 findings 1 and 2. Ordinary use and passive observation only; test machine changes are
# undone by the Clean-2 restore.
#   setup:      the Clean-2 restore checked inside; mike gets a temporary password (to unlock light-locker's
#               greeter); a temporary user utest with a password (for a second, active session). The passwords are
#               read from 0600 files outside the repository and typed at the greeter through the vbox keyboard
#   can WHO:    logind's CanPowerOff/CanReboot/CanSuspend asked as mike FROM INSIDE mike's graphical session (a
#               short-lived process is placed in that session's scope, so polkit and logind see the same subject as
#               cinnamon-session's own call), while the session is switched away. WHO=greeter: the greeter is in
#               front; WHO=utest: utest's session is active (logged in through the greeter beforehand)
#   activity:   mike's session Active and the logind sessions on seat0, sampled every 0.25 s for 25 s after
#               `loginctl activate` (for light-locker: does activation stick, or does the lock screen take seat0 back?)
set -u
SID() { loginctl show-user mike -p Display --value; }
in_session() {   # run "$@" as mike in mike's graphical session scope
  local s scope
  s=$(SID); scope=$(loginctl show-session "$s" -p Scope --value)
  sudo sh -c "echo \$\$ > /sys/fs/cgroup/user.slice/user-1000.slice/$scope/cgroup.procs && exec setpriv --reuid=1000 --regid=1000 --init-groups env DBUS_SYSTEM_BUS_ADDRESS=unix:path=/run/dbus/system_bus_socket $*"
}
case $1 in
setup)
  echo "== restore checked inside at $(date -u +%FT%TZ), boot $(uptime -s)"
  ls -d ~/.dirty 2>&1 | sed 's/^/  /'; touch ~/.dirty
  # the passwords come from ~/b003/pw-mike and ~/b003/pw-utest (mode 0600, copied from outside the repository,
  # deleted afterwards); they are never printed
  printf 'mike:%s\n' "$(cat ~/b003/pw-mike)" | sudo chpasswd && echo "  mike password set"
  id utest > /dev/null 2>&1 || sudo useradd -m -s /bin/bash utest
  printf 'utest:%s\n' "$(cat ~/b003/pw-utest)" | sudo chpasswd && echo "  utest password set: $(id utest)"
  rm -f ~/b003/pw-mike ~/b003/pw-utest
  echo "-- polkit defaults for the login1 power actions"
  for a in power-off power-off-multiple-sessions power-off-ignore-inhibit reboot reboot-multiple-sessions; do
    echo "  org.freedesktop.login1.$a: $(pkaction --verbose --action-id org.freedesktop.login1.$a 2>/dev/null | grep -E 'implicit (any|inactive|active)' | sed 's/.*implicit //' | xargs)"
  done
  ls /etc/polkit-1/rules.d/ /usr/share/polkit-1/rules.d/ 2>/dev/null | sed 's/^/  rules: /'
  ;;
live)
  # the live archive and full-upgrade, so the stack is the published one; the versions the measurements rest on
  until ! sudo fuser /var/lib/dpkg/lock-frontend /var/lib/dpkg/lock > /dev/null 2>&1; do sleep 5; done
  sudo install -m644 ~/b003/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
  sudo install -m644 ~/b003/unity-distro.sources /etc/apt/sources.list.d/unity-distro.sources
  sudo apt-get update -q > /tmp/upd.log 2>&1; echo "  update rc=$?"
  grep -hE "^Date" /var/lib/apt/lists/192.168.56.10*_InRelease | sed 's/^/  /'
  until ! sudo fuser /var/lib/dpkg/lock-frontend /var/lib/dpkg/lock > /dev/null 2>&1; do sleep 5; done
  sudo DEBIAN_FRONTEND=noninteractive apt-get full-upgrade -y -q > /tmp/fu.log 2>&1; echo "  full-upgrade rc=$?"
  dpkg-query -W light-locker unity-settings-daemon cinnamon-session unity polkitd systemd lightdm libpam-systemd 2>/dev/null | sed 's/^/  /'
  ;;
versions)
  dpkg-query -W light-locker unity-settings-daemon cinnamon-session unity polkitd systemd lightdm libpam-systemd 2>/dev/null | sed 's/^/  /'
  ;;
can)
  s=$(SID)
  echo "== can ($2) at $(date -u +%FT%TZ); mike's session $s active $(loginctl show-session $s -p Active --value)"
  loginctl list-sessions --no-legend | sed 's/^/  /'
  echo "  subject check: $(in_session cat /proc/self/cgroup | tail -1)"
  for m in CanPowerOff CanReboot CanSuspend; do
    echo "  $m: $(in_session busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager $m 2>&1)"
  done
  echo "  logind inhibitors:"; systemd-inhibit --list --no-legend 2>/dev/null | sed 's/^/    /'
  ;;
utest-tty)
  # a second user's session made active on seat0 without typing a password: getty autologin for utest on tty3,
  # then chvt 3 (test machine only; the Clean-2 restore removes it)
  sudo mkdir -p /etc/systemd/system/getty@tty3.service.d
  printf '[Service]\nExecStart=\nExecStart=-/sbin/agetty --autologin utest --noclear %%I $TERM\n' | sudo tee /etc/systemd/system/getty@tty3.service.d/b003.conf > /dev/null
  sudo systemctl daemon-reload; sudo systemctl restart getty@tty3.service; sleep 3
  sudo chvt 3; sleep 5
  echo "  seat0 active session: $(loginctl show-seat seat0 -p ActiveSession --value)"
  loginctl list-sessions --no-legend | sed 's/^/  /'
  ;;
unlock)
  # light-locker unlocked through logind (loginctl unlock-session), no password typed
  s=$(SID); sudo loginctl unlock-session "$s"; echo "  [$(cut -d' ' -f1 /proc/uptime)] loginctl unlock-session rc=$?"
  ;;
cgroup)
  # where the session manager runs: in the logind session scope (terminate-session SIGTERMs it) or in a user service
  for p in $(pgrep -x -u "$(id -u)" cinnamon-sessio); do
    echo "  pid $p: $(tr '\0' ' ' < /proc/$p/cmdline | cut -c1-90)"
    echo "    cgroup: $(cut -d: -f3 /proc/$p/cgroup)"
  done
  s=$(SID); echo "  mike's display session $s scope: $(loginctl show-session $s -p Scope --value)"
  systemctl --user show -p ActiveState,MainPID,KillMode,TimeoutStopUSec unity-session.service 2>/dev/null | sed 's/^/  unity-session.service: /'
  ;;
activity)
  s=$(SID)
  echo "== activity at $(date -u +%FT%TZ); mike's session $s"
  sudo loginctl activate "$s"; echo "  [$(cut -d' ' -f1 /proc/uptime)] loginctl activate rc=$?"
  last=
  for i in $(seq ${2:-100}); do
    now="Active=$(loginctl show-session $s -p Active --value) LockedHint=$(loginctl show-session $s -p LockedHint --value) seat0-active=$(loginctl show-seat seat0 -p ActiveSession --value)"
    [ "$now" != "$last" ] && echo "  [$(cut -d' ' -f1 /proc/uptime)] $now"
    last=$now; sleep 0.25
  done
  echo "  [$(cut -d' ' -f1 /proc/uptime)] end; sessions:"; loginctl list-sessions --no-legend | sed 's/^/    /'
  ;;
esac
