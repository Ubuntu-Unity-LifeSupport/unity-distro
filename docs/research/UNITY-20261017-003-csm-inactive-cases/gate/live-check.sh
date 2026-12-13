#!/bin/bash
# live-check.sh STEP - UNITY-20261017-003 on target2 from Clean-2 (as mike over ssh): the published +unity12.
#   install  live archive source; cinnamon-session, cinnamon-session-common and unity from it; versions, dpkg -V,
#            the downloaded debs' sha256
#   session  after a cold start: the running session manager (version, age, binary), the logind session
#   logout   Logout(1) from the foreground session (no dialog): the session manager ends, its journal lines
set -u
csm() { pgrep -x cinnamon-sessio | head -1; }
case $1 in
install)
  echo "== install $(date -u +%FT%TZ), boot $(uptime -s)"; ls -d ~/.dirty 2>&1 | sed 's/^/  /'; touch ~/.dirty
  sudo install -D -m644 /home/mike/p1/unity-distro.asc /etc/apt/keyrings/unity-distro.asc
  printf '%s\n' 'Types: deb' 'URIs: http://192.168.56.10:8080/' 'Suites: resolute' 'Components: main' \
    'Architectures: amd64' 'Signed-By: /etc/apt/keyrings/unity-distro.asc' | sudo tee /etc/apt/sources.list.d/unity-distro.sources > /dev/null
  sudo apt-get update -q > /home/mike/p1/upd.log 2>&1; echo "  update rc=$?"
  apt-cache policy cinnamon-session | sed -n '1,4p' | sed 's/^/  /'
  sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=900 install -y -q cinnamon-session cinnamon-session-common unity > /home/mike/p1/inst.log 2>&1; echo "  install rc=$?"
  dpkg-query -W cinnamon-session cinnamon-session-common unity | sed 's/^/  /'
  sudo dpkg -V cinnamon-session cinnamon-session-common; echo "  dpkg -V rc=$?"
  sha256sum /var/cache/apt/archives/cinnamon-session_6.4.2-1+unity12_amd64.deb /var/cache/apt/archives/cinnamon-session-common_6.4.2-1+unity12_all.deb | sed 's/^/  /'
  ;;
session)
  p=$(csm)
  echo "== session $(date -u +%FT%TZ), boot $(uptime -s), $(timedatectl show -p NTPSynchronized)"
  echo "  $(dpkg-query -W -f='cinnamon-session ${Version}' cinnamon-session); pid ${p:-none}, age $( [ -n "$p" ] && ps -o etimes= -p "$p" | tr -d ' ') s; exe $(readlink /proc/$p/exe)"
  echo "  binary sha256 $(sha256sum /usr/bin/cinnamon-session | cut -c1-16)"
  loginctl list-sessions --no-legend | sed 's/^/  session: /'
  ;;
logout)
  p=$(csm)
  export $(tr '\0' '\n' < /proc/$p/environ | grep -E '^(DISPLAY|XAUTHORITY|DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=')
  echo "== logout $(date -u +%FT%TZ): cinnamon-session $p, Logout(1) from the foreground"
  gdbus call --session --dest org.gnome.SessionManager --object-path /org/gnome/SessionManager \
    --method org.gnome.SessionManager.Logout 1 2>&1 | sed 's/^/  reply: /'
  for i in $(seq 30); do kill -0 "$p" 2> /dev/null || break; sleep 1; done
  kill -0 "$p" 2> /dev/null && echo "  after 30 s: cinnamon-session $p still running" || echo "  cinnamon-session $p gone after about $i s"
  journalctl -b --no-pager -o short-iso _PID="$p" | tail -12 | sed 's/^/  journal: /'
  sleep 10; loginctl list-sessions --no-legend | sed 's/^/  session after: /'
  ;;
esac
