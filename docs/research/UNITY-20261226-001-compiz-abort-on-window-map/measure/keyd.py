#!/usr/bin/python3
# keyd.py - root, test machine (UNITY-20261223-014): a uinput keyboard that presses keys by evdev key code on request.
# Reads lines from the FIFO /run/p4/in; each line is tokens separated by spaces:
#   ctrl+shift+c   press the keys in order, release in reverse order (a chord)
#   down:ctrl  up:ctrl   press or release one key        sleep:0.3   wait
#   type:hello   tap the letter/digit keys one by one (key positions, whatever the layout)
# After a line is done it writes "ok" to /run/p4/out. "quit" ends it. Keys are physical positions of a US keyboard.
import fcntl, os, struct, sys, time
K = dict(esc=1, minus=12, equal=13, backspace=14, tab=15, enter=28, ctrl=29, shift=42, rshift=54, alt=56, space=57, capslock=58,
         rctrl=97, ralt=100, home=102, up=103, pgup=104, left=105, right=106, end=107, down=108, pgdn=109, insert=110, delete=111,
         super=125, menu=127, comma=51, dot=52, slash=53, semicolon=39, apostrophe=40, grave=41, leftbrace=26, rightbrace=27, backslash=43)
K.update(zip('1234567890', range(2, 12))); K.update(zip('qwertyuiop', range(16, 26))); K.update(zip('asdfghjkl', range(30, 39)))
K.update(zip('zxcvbnm', range(44, 51))); K.update({'f%d' % i: 58 + i for i in range(1, 11)}); K.update(f11=87, f12=88)
K.update(print=99)
K.update(kp7=71, kp8=72, kp9=73, kp4=75, kp5=76, kp6=77, kp1=79, kp2=80, kp3=81, kp0=82)
D = '/run/p4'; uid = int(sys.argv[1]) if len(sys.argv) > 1 else 1000
os.makedirs(D, exist_ok=True); os.chown(D, uid, uid); os.chmod(D, 0o700)
for f in ('in', 'out'):
    p = os.path.join(D, f)
    if not os.path.exists(p): os.mkfifo(p); os.chown(p, uid, uid)
fd = os.open('/dev/uinput', os.O_WRONLY | os.O_NONBLOCK); fcntl.ioctl(fd, 0x40045564, 1)
for k in range(1, 128): fcntl.ioctl(fd, 0x40045565, k)
os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'p14 test keyboard', 3, 1, 1, 1, 0, *[0] * 256)); fcntl.ioctl(fd, 0x5501); time.sleep(1)
def ev(k, v): os.write(fd, struct.pack('llHHi', 0, 0, 1, k, v) + struct.pack('llHHi', 0, 0, 0, 0, 0)); time.sleep(0.03)
def do(tok):
    if tok.startswith('sleep:'): time.sleep(float(tok[6:]))
    elif tok.startswith('down:'): ev(K[tok[5:]], 1)
    elif tok.startswith('up:'): ev(K[tok[3:]], 0)
    elif tok.startswith('type:'):
        for c in tok[5:]: ev(K[c], 1); ev(K[c], 0)
    else:
        ks = [K[x] for x in tok.split('+')]
        for k in ks: ev(k, 1)
        time.sleep(0.05)
        for k in reversed(ks): ev(k, 0)
while True:
    with open(D + '/in') as f: lines = f.read().splitlines()
    res = 'ok'
    for line in lines:
        if line.strip() == 'quit': res = 'quit'; break
        try:
            for tok in line.split(): do(tok)
        except Exception as e: res = 'error %r' % e
    with open(D + '/out', 'w') as f: f.write(res + '\n')
    if res == 'quit': break
