#!/usr/bin/python3
# watch.py NAME SECONDS [untilzero] - guest, passive: every 5 s one line with everything that can say "locked" and with the X screen saver's own state. ~/p1/ll/NAME.txt
import ctypes, subprocess, sys, time, re
name, secs = sys.argv[1], int(sys.argv[2]); uz = len(sys.argv) > 3
X = ctypes.CDLL('libX11.so.6'); S = ctypes.CDLL('libXss.so.1')
class I(ctypes.Structure): _fields_ = [('w', ctypes.c_ulong), ('state', ctypes.c_int), ('kind', ctypes.c_int), ('til', ctypes.c_ulong), ('idle', ctypes.c_ulong), ('mask', ctypes.c_ulong)]
X.XOpenDisplay.restype = ctypes.c_void_p; X.XDefaultRootWindow.restype = ctypes.c_ulong; X.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
S.XScreenSaverQueryInfo.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.POINTER(I)]
d = X.XOpenDisplay(None); root = X.XDefaultRootWindow(d); i = I()
def r(*a):
    try: return subprocess.run(a, capture_output=True, text=True, timeout=3).stdout.strip()
    except subprocess.TimeoutExpired: return 'TIMEOUT'
def call(*a): return r('gdbus', 'call', '--session', *a)
sess = [l.split()[0] for l in r('loginctl', 'list-sessions', '--no-legend').splitlines() if 'seat0' in l and ' mike ' in l]
f = open('/home/mike/p1/ll/%s.txt' % name, 'a', buffering=1)
f.write('session %s; columns: seconds, UTC | X saver timeout, X saver state (0 off 1 on 3 disabled), X idle s | DPMS times, monitor | presence | LockedHint, Unity IsLocked, saver GetActive | login screens, VT | light-locker\n' % sess)
t0 = time.time(); k = 0; seen = set()
while time.time() - t0 < secs:
    S.XScreenSaverQueryInfo(d, root, ctypes.byref(i)); q = r('xset', 'q')
    to = re.search(r'timeout:\s+(\d+)', q); dp = re.search(r'Standby: (\d+)\s+Suspend: (\d+)\s+Off: (\d+)', q); mon = re.search(r'Monitor is (.*)', q)
    pres = re.findall(r'\d+', call('-d', 'org.gnome.SessionManager', '-o', '/org/gnome/SessionManager/Presence', '-m', 'org.freedesktop.DBus.Properties.Get', 'org.gnome.SessionManager.Presence', 'status'))
    ul = call('-d', 'com.canonical.Unity', '-o', '/com/canonical/Unity/Session', '-m', 'com.canonical.Unity.Session.IsLocked').strip('(),')
    ga = call('-d', 'org.gnome.ScreenSaver', '-o', '/org/gnome/ScreenSaver', '-m', 'org.gnome.ScreenSaver.GetActive').strip('(),')
    hint = ','.join(r('loginctl', 'show-session', s, '-p', 'LockedHint', '--value') for s in sess)
    ls = r('loginctl', 'list-sessions', '--no-legend'); gr = sum('greeter' in l for l in ls.splitlines())
    vt = open('/sys/class/tty/tty0/active').read().strip(); ll = r('pgrep', '-u', 'mike', '-x', 'light-locker').replace('\n', ',')
    f.write('%4d %s | timeout %s state %d idle %d | dpms %s %s | presence %s | hint %s unity %s active %s | greeters %d %s | ll %s\n' % (time.time() - t0, time.strftime('%H:%M:%S', time.gmtime()), to and to.group(1), i.state, i.idle // 1000, dp and '/'.join(dp.groups()), mon and mon.group(1), pres[-1:] and pres[-1], hint, ul, ga, gr, vt, ll or 'none'))
    if uz and to and to.group(1) == '0': f.write('timeout is 0 again\n'); break
    k += 1; time.sleep(max(0, t0 + 5 * k - time.time()))
f.write('END\n')
