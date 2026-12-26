#!/bin/bash
# vtback.sh TAG - test machine: to a text console for 20 s and back; is the session shown, unlocked, taking keys, 10 s later
cd ~/p4; I=$(loginctl list-sessions --no-legend | awk '$3=="mike" && $4=="seat0"{print $1}'); s() { echo "$(date -u +%T) VT $(cat /sys/class/tty/tty0/active) $(loginctl show-session $I -p Active -p LockedHint | tr '\n' ' ')"; }
(setsid xterm >/dev/null 2>&1 &); sleep 3; echo "$1 before $(s)"; V=$(cat /sys/class/tty/tty0/active); sudo chvt 3; sleep 20; echo "away $(s)"; sudo chvt ${V#tty}; sleep 10; echo "back $(s)"
rm -f /tmp/vtb; python3 kb.py key type:touch space slash type:tmp slash type:vtb enter; sleep 1; echo "typed command ran: $(test -e /tmp/vtb && echo yes || echo NO)"; rm -f /tmp/vtb; python3 kb.py shot vtback-$1; python3 -c "
import gi; gi.require_version('GdkPixbuf','2.0')
from gi.repository import GdkPixbuf
p=GdkPixbuf.Pixbuf.new_from_file('/home/mike/p4/vtback-$1.png').get_pixels(); print('picture mean brightness %.0f (0 = black)' % (sum(p[::997])/len(p[::997])))"
for p in $(pidof xterm); do kill $p; done
