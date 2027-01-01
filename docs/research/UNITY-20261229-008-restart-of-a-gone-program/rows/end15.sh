#!/bin/bash
# end15.sh crashes FROM TO | state TAG - target, as mike over ssh (UNITY-20261229-008): ends of the session manager by a signal in the
# journal between two local times; what runs now
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1
export LC_ALL=C
case $1 in
crashes)
  S journalctl -q --no-pager -o short --since "$2" --until "$3" > /tmp/j15.txt
  echo "journal $2 to $3: $(wc -l < /tmp/j15.txt) lines, session manager started $(grep -c 'Started unity-session.service' /tmp/j15.txt) times"
  echo "  ended by a signal or a core: $(grep -c 'unity-session.service: Main process exited, code=\(dumped\|killed\)' /tmp/j15.txt)"
  grep 'unity-session.service: \(Main process exited\|Failed with\)' /tmp/j15.txt | sed 's/.*unity-session.service: /    /' | sort | uniq -c
  echo "  GLib's message: $(grep -c 'cinnamon-session-binary.*GError set over the top' /tmp/j15.txt)"
  echo "  any other program with a core: $(grep 'code=dumped' /tmp/j15.txt | grep -v unity-session.service | sed 's/.*\]: //' | sort | uniq -c | tr '\n' ';')" ;;
state)
  B=/usr/lib/x86_64-linux-gnu/cinnamon-session/cinnamon-session-binary
  m=$(ps -eo pid=,args= | awk '/[c]innamon-session-binary/{print $1}' | head -1)
  echo "$(date -u +%T) $2: up $(cut -d. -f1 /proc/uptime) s, $(dpkg-query -W -f '${Version}' cinnamon-session), session manager $m"
  [ "$(readlink /proc/$m/exe)" = $B ] && echo "  running = installed file, sha256 $(sha256sum $B | cut -c1-64)"
  [ -f argv8.out ] && bash s.sh python3 r4.py check "$2" | grep '!!\|right' ;;
esac
