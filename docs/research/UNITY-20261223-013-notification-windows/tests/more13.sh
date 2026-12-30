#!/bin/bash
# more13.sh - target: long text with a default action: wheel, drag of the bar, click on the text, click on the title; then a queued bubble replaced; then the names
S() { echo 2020 | sudo -S -p "" "$@"; }; pos() { bash ~/p4/s.sh python3 ~/p4/scrollpos.py 2>/dev/null | grep "scroll bar" | tail -1; }; sig() { tail -n +2 ~/p4/r13-longdef.txt | xargs; }
bash ~/p4/r13.sh longdef 30; sleep 3; echo "start: $(pos)"
S python3 ~/p4/ptr.py move 1080 300 wait 0.3 wheel 3; echo "wheel over the text: $(pos) | signals: $(sig)"
S python3 ~/p4/ptr.py move 1226 300 wait 0.3 drag 1226 290 1226 380; echo "bar dragged: $(pos) | signals: $(sig)"
S python3 ~/p4/mouse.py 1080 300; sleep 0.5; echo "click on the text: signals: $(sig)"
S python3 ~/p4/mouse.py 1010 231; sleep 0.5; echo "click on the title: signals: $(sig)"
sleep 1; bash ~/p4/r13.sh names 40; sleep 3
