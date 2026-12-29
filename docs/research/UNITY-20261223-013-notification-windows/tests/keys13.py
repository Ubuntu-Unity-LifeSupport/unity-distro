#!/usr/bin/python3
"""keys13.py MESSAGES - test machine, AS ROOT: a person types into a text window while messages with buttons come.

A uinput keyboard types words, spaces and Enter at about 12 keys a second; every 1.5 s a message with the buttons
Delete and Keep comes from an ordinary client. At the end the window's text is compared with what was typed."""
import fcntl
import os
import struct
import subprocess
import sys
import time

N = int(sys.argv[1])
SESSION = ['runuser', '-u', 'mike', '--', 'bash', '/home/mike/p4/s.sh']
TEXT = '''
import gi, sys
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk, GLib
w = Gtk.Window(title="letter"); t = Gtk.TextView(); w.add(t); w.set_default_size(520, 420); w.show_all(); w.present()
def end():
    b = t.get_buffer(); sys.stdout.write(b.get_text(b.get_start_iter(), b.get_end_iter(), True)); Gtk.main_quit()
import signal
GLib.unix_signal_add(0, signal.SIGUSR1, end); Gtk.main()
'''
CODE = dict(zip('qwertyuiop', range(16, 26))) | dict(zip('asdfghjkl', range(30, 39))) | dict(zip('zxcvbnm', range(44, 51))) | {' ': 57, '\n': 28}
fd = os.open('/dev/uinput', os.O_WRONLY)
fcntl.ioctl(fd, 0x40045564, 1)
for k in CODE.values():
    fcntl.ioctl(fd, 0x40045565, k)
os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'p13 test keyboard', 3, 1, 2, 1, 0, *[0] * 256))
fcntl.ioctl(fd, 0x5501)
time.sleep(1.5)
subprocess.run(SESSION + ['xset', 'r', 'off'])
win = subprocess.Popen(SESSION + ['python3', '-c', TEXT], stdout=subprocess.PIPE, text=True)
time.sleep(4)
client = subprocess.Popen(SESSION + ['bash', '-c', 'for i in $(seq 1 %d); do python3 ~/p4/notif.py 25 "Message $i:while somebody types:del=Delete,keep=Keep" & sleep 1.5; done; wait' % N],
                          stdout=subprocess.PIPE, text=True)
typed = []
words = 'the quick brown fox jumps over a lazy dog and goes home '.split(' ')[:-1]
end = time.time() + N * 1.5 + 3
i = 0
while time.time() < end:
    w = words[i % len(words)] + ('\n' if i % 7 == 6 else ' ')
    i += 1
    for c in w:
        for v in (1, 0):
            os.write(fd, struct.pack('llHHi', 0, 0, 1, CODE[c], v) + struct.pack('llHHi', 0, 0, 0, 0, 0))
            time.sleep(0.02)
        typed.append(c)
        time.sleep(0.04)
time.sleep(1)
pid = subprocess.run(['pgrep', '-P', str(win.pid)], capture_output=True, text=True).stdout.split()
os.kill(int(pid[0]) if pid else win.pid, 10)
got = win.communicate(timeout=10)[0]
out = client.communicate(timeout=60)[0]
typed = ''.join(typed)
subprocess.run(SESSION + ['xset', 'r', 'on'])
print('typed %d characters, %d spaces, %d Enter' % (len(typed), typed.count(' '), typed.count('\n')))
print('arrived %d; the same: %s' % (len(got), got == typed))
print('messages: %d numbers given, actions sent: %d, closed: %d' % (out.count('-> number'), out.count('ActionInvoked'), out.count('NotificationClosed')))
if got != typed:
    print(repr(got[:300]))
