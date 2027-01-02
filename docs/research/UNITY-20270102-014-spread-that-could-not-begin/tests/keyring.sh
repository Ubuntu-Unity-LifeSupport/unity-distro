#!/bin/bash
# keyring.sh ask|click N|cancel - target: the ordinary password question of the keyring (gcr-prompter), asked for by pinentry-gnome3 as gpg does it; Pluma with two windows is active
S() { echo 2020 | sudo -S -p "" "$@"; }
cd ~/p4 || exit 1; export LC_ALL=C.UTF-8
case $1 in
ask) bash prep.sh; ps -C xterm -o pid= | xargs -r kill; sleep 1; (printf 'SETTITLE Passphrase\nSETDESC p9 test question\nSETPROMPT Passphrase:\nGETPIN\nBYE\n' | bash s.sh pinentry-gnome3 > /tmp/p9pin.txt 2>&1 &); sleep 5; echo "keyboard held: $(bash s.sh python3 grab.py); prompter runs: $(ps -C gcr-prompter -o pid= | wc -l)";;
click) bash secure.sh click "$2";;
cancel) bash s.sh python3 kb.py key esc sleep:2; echo "keyboard held: $(bash s.sh python3 grab.py); $(tr '\n' '|' < /tmp/p9pin.txt)";;
esac
