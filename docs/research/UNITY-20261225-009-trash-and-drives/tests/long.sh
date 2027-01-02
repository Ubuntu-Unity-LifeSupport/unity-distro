cd ~/p4; export LC_ALL=C.UTF-8
S() { echo 2020 | sudo -S -p "" "$@"; }
python3 kb.py key esc; sleep 1; ps -C nemo,update-notifier -o pid= | xargs -r kill; bash s.sh gio trash --empty; sleep 2; echo "files in the trash: $(bash s.sh gio list trash: | wc -l)"
w() { python3 kb.py wins | grep -c Корзина; }
t() { # HOW WAIT
  sleep "$2"; if [ "$1" = key ]; then python3 kb.py key super+t; else S python3 mouse.py 32 768; fi
  for i in 1 2 3 4 5 6 7 8; do [ "$(w)" -gt 0 ] && break; sleep 0.3; done; [ "$(w)" -gt 0 ] && { r=opened; sleep 1; python3 kb.py key alt+f4; } || r=NOTHING; echo "$(date -u +%T) $1 after $2 s: $r"; }
echo "-- pauses of 90 s, key"; for i in 1 2 3 4; do t key 90; done
echo "-- mouse: a click, closed, a click 5 s later, then 45 s later"; t click 60; t click 5; t click 45; t click 5
