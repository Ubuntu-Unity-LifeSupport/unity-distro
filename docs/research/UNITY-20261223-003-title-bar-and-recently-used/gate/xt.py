#!/usr/bin/python3
# xt.py NAME N - guest: XTerm started from the Dash N times, the first one is the first search of the session. Same dash(), windows(), events() as ev.py. Each start is one row: how many access events zeitgeist stored for the program, their time and actor.
# Starts: Dash (Super, type, Enter) and Launcher (Super+N on a favourite). Zeitgeist's own database is read, not the Dash.
import os, re, sqlite3, subprocess as S, sys, time
from gi.repository import Gio, GLib
os.environ['XDG_RUNTIME_DIR'] = '/run/user/1000'; os.environ['DBUS_SESSION_BUS_ADDRESS'] = 'unix:path=/run/user/1000/bus'
pid = S.run(['pgrep', '-u', 'mike', '-x', 'compiz'], stdout=S.PIPE, text=True).stdout.split()[0]
for x in open('/proc/%s/environ' % pid, errors='replace').read().split('\0'):
    if x.startswith(('DISPLAY=', 'XAUTHORITY=')): os.environ.__setitem__(*x.split('=', 1))
D = os.path.expanduser('~/p1/ev/'); os.makedirs(D, exist_ok=True); log = open(D + sys.argv[1] + '.txt', 'a', buffering=1)
def say(t): log.write(time.strftime('%H:%M:%SZ ', time.gmtime()) + t + '\n')
run = lambda *a: S.run(a, stdout=S.PIPE, stderr=S.DEVNULL, text=True).stdout.strip()
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
def zg(path, iface, m, args): return bus.call_sync('org.gnome.zeitgeist.Engine', path, iface, m, args, None, 0, 20000, None)
def events(t0):
    c = sqlite3.connect('file:%s?mode=ro' % os.path.expanduser('~/.local/share/zeitgeist/activity.sqlite'), uri=True)
    r = c.execute("select timestamp,interpretation,actor_uri,subj_uri,subj_text,subj_mimetype,manifestation from event_view where timestamp>? and subj_uri like 'application://%' order by timestamp", (int(t0 * 1000) - 50,)).fetchall(); c.close(); return r
def windows(cls): return len(run('xdotool', 'search', '--onlyvisible', '--class', cls).split())
def dash(word): run('xdotool', 'key', 'Escape'); time.sleep(0.5); run('xdotool', 'key', 'super'); time.sleep(3); run('xdotool', 'type', '--delay', '70', word); time.sleep(3.5); t = time.time(); run('xdotool', 'key', 'Return'); return t
def launcher(n): run('xdotool', 'key', 'Escape'); time.sleep(0.5); t = time.time(); run('xdotool', 'key', 'super+%d' % n); return t
def close(prog): S.run(['pkill', '-x', prog]); time.sleep(1.5)
def row(name, start, prog, cls, uri, want, keep=False, wait=9):
    t = start(); up = None
    while time.time() - t < wait:
        if up is None and windows(cls): up = time.time() - t
        time.sleep(0.1)
    e = [x for x in events(t) if x[1] == 1]; mine = [x for x in e if x[3] == 'application://' + uri]
    say('%-46s %s: %d event(s), wanted %d %s; window after %s s; time off by %s s; actors %s; other programs %s' % (name, uri, len(mine), want, 'OK' if len(mine) == want else '** DIFFERENT **', '%.1f' % up if up else 'none', ','.join('%.2f' % (x[0] / 1000 - t) for x in mine) or '-', ','.join(str(x[2]) for x in mine) or '-', [x[3] for x in e if x not in mine]))
    keep or close(prog)
X = ('xterm', 'xterm', 'debian-xterm.desktop')
os.path.isdir(D + 'xt') or os.mkdir(D + 'xt')
run('gsettings', 'set', 'org.gnome.desktop.session', 'idle-delay', '0')
say('== %s unity %s boot %s, starts %s' % (sys.argv[1], run('dpkg-query', '-W', '-f', '${Version}', 'unity'), open('/proc/sys/kernel/random/boot_id').read()[:8], run('sh', '-c', 'uptime -p')))
for n in range(1, int(sys.argv[2]) + 1):
    t = dash('xterm'); up = None
    while time.time() - t < 30 and not (up and time.time() - t > up + 3):
        if up is None and windows('xterm'): up = time.time() - t
        time.sleep(0.1)
    e = [x for x in events(t) if x[1] == 1]
    say('try %d: window after %s s, events %s' % (n, '%.1f' % up if up else 'NONE', [x[3] for x in e]))
    if up is None: S.run(['gnome-screenshot', '-f', D + 'xt/%s-%d.png' % (sys.argv[1], n)]); run('xdotool', 'key', 'Escape')
    S.run(['pkill', '-x', 'xterm']); time.sleep(1.5)
say('DONE')
