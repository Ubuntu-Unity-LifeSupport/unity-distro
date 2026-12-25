#!/usr/bin/python3
# vnckeys.py HOST PORT KEYSPEC... - a minimal, ordinary VNC client (RFB 3.8, no authentication): connects, completes
# the handshake as any viewer does, and sends key presses and releases. KEYSPEC is a keysym name from the table
# below, or A+B for B typed while A is held. Used for one test row of UNITY-20261224-006 (TigerVNC's Xorg module).
import socket, struct, sys, time
SYM = {'z': 0x7a, 'y': 0x79, 'a': 0x61, 'A': 0x41, 'exclam': 0x21, 'Shift_L': 0xffe1, 'Alt_L': 0xffe9,
       'odiaeresis': 0xf6, 'semicolon': 0x3b, '1': 0x31}
def recv(s, n):
    b = b''
    while len(b) < n:
        c = s.recv(n - len(b))
        if not c: raise SystemExit('connection closed by the server after %d of %d bytes' % (len(b), n))
        b += c
    return b
s = socket.create_connection((sys.argv[1], int(sys.argv[2])), timeout=15)
ver = recv(s, 12); s.sendall(b'RFB 003.008\n')
n = recv(s, 1)[0]
if n == 0: raise SystemExit('server refused: ' + recv(s, struct.unpack('>I', recv(s, 4))[0]).decode(errors='replace'))
types = list(recv(s, n))
if 1 not in types: raise SystemExit('server offers no security type None: %s' % types)
s.sendall(b'\x01'); res = struct.unpack('>I', recv(s, 4))[0]
if res: raise SystemExit('security result %d' % res)
s.sendall(b'\x01')                                   # ClientInit, shared
w, h = struct.unpack('>HH', recv(s, 4)); recv(s, 16); name = recv(s, struct.unpack('>I', recv(s, 4))[0]).decode(errors='replace')
print('connected: %s, %dx%d, desktop name %r' % (ver.decode().strip(), w, h, name), flush=True)
def key(sym, down): s.sendall(struct.pack('>BBHI', 4, 1 if down else 0, 0, SYM[sym])); time.sleep(0.15)
for spec in sys.argv[3:]:
    parts = spec.split('+')
    for p in parts[:-1]: key(p, True)
    key(parts[-1], True); key(parts[-1], False)
    for p in reversed(parts[:-1]): key(p, False)
    print('sent', spec, flush=True); time.sleep(0.3)
time.sleep(1); s.close(); print('closed')
