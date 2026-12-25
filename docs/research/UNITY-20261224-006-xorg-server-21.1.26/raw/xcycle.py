#!/usr/bin/python3
# xcycle.py - as root on target, Unity session of mike open and unlocked on tty7 (UNITY-20261224-006).
# Regression rows that put the X server through its ordinary life: three logout / password-login cycles (each ends
# one X server and starts another), two VT switches away and back, one lock and unlock by password.
# Keys are typed through a uinput keyboard, as a person would. Nothing is provoked.
import fcntl, os, struct, subprocess as S, sys, time
K = {'2': 3, '0': 11, 'enter': 28, 'ctrl': 29, 'alt': 56, 'l': 38}
fd = os.open('/dev/uinput', os.O_WRONLY | os.O_NONBLOCK); fcntl.ioctl(fd, 0x40045564, 1)
for k in range(1, 120): fcntl.ioctl(fd, 0x40045565, k)
os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'test keyboard', 3, 1, 1, 1, 0, *[0] * 256)); fcntl.ioctl(fd, 0x5501); time.sleep(2)
def ev(k, v): os.write(fd, struct.pack('llHHi', 0, 0, 1, K[k], v) + struct.pack('llHHi', 0, 0, 0, 0, 0)); time.sleep(0.04)
def password():
    for c in '2020': ev(c, 1); ev(c, 0)
    ev('enter', 1); ev('enter', 0)
r = lambda *a: S.run(a, capture_output=True, text=True).stdout
vt = lambda: open('/sys/class/tty/tty0/active').read().strip()
sess = lambda: [l.split()[0] for l in r('loginctl', 'list-sessions', '--no-legend').splitlines() if ' mike ' in l and 'seat0' in l]
hint = lambda: r('loginctl', 'show-session', sess()[0], '-p', 'LockedHint', '--value').strip() if sess() else '-'
xpids = lambda: r('pgrep', '-x', 'Xorg').split()
ee = lambda: sum(open(f, errors='replace').read().count('(EE)') - 1 for f in ('/var/log/Xorg.0.log',) if os.path.exists(f))
mike = ['runuser', '-u', 'mike', '--', 'env', 'DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus', 'DISPLAY=:0', 'XAUTHORITY=/home/mike/.Xauthority']
LOG = '/var/log/lightdm/lightdm.log'
def wait(f, s):
    e = time.monotonic() + s
    while not f():
        if time.monotonic() > e: return False
        time.sleep(0.1)
    return True
def say(*a): print(time.strftime('%T'), *a, flush=True)
say('start: Xorg', xpids(), 'vt', vt(), 'session', sess(), 'LockedHint', hint(), '(EE) lines', ee(), 'server', r('dpkg-query', '-W', '-f', '${Version}', 'xserver-xorg-core'))
if not sess() or vt() != 'tty7' or hint() != 'no': say('STOP: the session is not open on tty7'); sys.exit(1)
for n in (1, 2, 3):
    old = sess()[0]; x0 = xpids(); size = os.path.getsize(LOG); t = time.monotonic()
    S.run(mike + ['gdbus', 'call', '--session', '--dest', 'org.gnome.SessionManager', '--object-path', '/org/gnome/SessionManager', '--method', 'org.gnome.SessionManager.Logout', '1'], capture_output=True)
    gone = wait(lambda: old not in sess(), 60); t1 = time.monotonic() - t
    gre = wait(lambda: b'Prompt greeter' in open(LOG, 'rb').read()[size:] or b'Greeter connected' in open(LOG, 'rb').read()[size:], 40); time.sleep(4)
    password(); ok = wait(sess, 25); t2 = time.monotonic()
    comp = wait(lambda: r('pgrep', '-u', 'mike', '-x', 'compiz'), 90) and wait(lambda: r('pgrep', '-u', 'mike', '-x', 'nemo-desktop'), 60)
    time.sleep(6)
    say('cycle %d: logout until the session is gone %.1f s (%s); greeter %s; password login: session %s, desktop up %s after %.0f s; Xorg %s -> %s; (EE) lines %d; failed user units: %s' % (
        n, t1, gone, gre, sess(), comp, time.monotonic() - t2, x0, xpids(), ee(), r(*mike, 'systemctl', '--user', '--failed', '--no-legend').strip().replace('\n', '; ') or 'none'))
    if not (gone and ok and comp): say('STOP in cycle', n); sys.exit(1)
x0 = xpids()
for n in (1, 2):
    S.run(['chvt', '1']); time.sleep(3); a = vt(); S.run(['chvt', '7']); time.sleep(4)
    act = r('loginctl', 'show-session', sess()[0], '-p', 'Active', '--value').strip()
    say('VT switch %d: away to %s, back to %s; session Active %s; Xorg %s; compiz %s' % (n, a, vt(), act, 'same' if xpids() == x0 else 'CHANGED %s' % xpids(), 'running' if r('pgrep', '-x', 'compiz') else 'GONE'))
time.sleep(2); size = os.path.getsize(LOG)
[ev(k, 1) for k in ('ctrl', 'alt', 'l')]; [ev(k, 0) for k in ('l', 'alt', 'ctrl')]
locked = wait(lambda: hint() == 'yes', 20); front = wait(lambda: b'Prompt greeter' in open(LOG, 'rb').read()[size:], 20); time.sleep(5); v1 = vt()
password(); un = wait(lambda: hint() == 'no' and vt() == 'tty7', 20); time.sleep(3)
say('lock by Ctrl+Alt+L: LockedHint yes %s, greeter prompt %s, front VT %s; right password: unlocked %s (LockedHint %s, %s); Xorg of the session %s' % (
    locked, front, v1, un, hint(), vt(), 'still there' if x0[0] in xpids() else 'GONE'))
say('end: Xorg', xpids(), '(EE) lines', ee(), 'crash files', len(os.listdir('/var/crash')), 'compiz', 'running' if r('pgrep', '-x', 'compiz') else 'GONE')
