#!/usr/bin/python3
# ex.py NAME (first part as ev.py) - guest, unlocked Unity session, UNITY-20261223-003 part B. Each start is one row: how many access events zeitgeist stored for the program, their time and actor.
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
M = ('gnome-mines', 'mines', 'org.gnome.Mines.desktop'); U = ('gnome-sudoku', 'sudoku', 'org.gnome.Sudoku.desktop'); X = ('xterm', 'xterm', 'debian-xterm.desktop')
def tmpl(actor='', subj=None):
    ev = ['', '', '', '', actor, '']; subs = [[subj, '', '', '', '', '', '', '']] if subj is not None else []
    return GLib.Variant('(asaasay)', (ev, subs, b''))
def block(i, t): zg('/org/gnome/zeitgeist/blacklist', 'org.gnome.zeitgeist.Blacklist', 'AddTemplate', GLib.Variant.new_tuple(GLib.Variant('s', i), t))
def unblock(i): zg('/org/gnome/zeitgeist/blacklist', 'org.gnome.zeitgeist.Blacklist', 'RemoveTemplate', GLib.Variant('(s)', (i,)))
def templates(): return zg('/org/gnome/zeitgeist/blacklist', 'org.gnome.zeitgeist.Blacklist', 'GetTemplates', None).unpack()[0]

def raw(t, uri): return [x for x in events(t) if x[3] == 'application://' + uri]
A = os.path.expanduser('~/.local/share/applications/org.test.Nobody.desktop')
old = run('gsettings', 'get', 'com.canonical.Unity.Launcher', 'favorites'); say('== %s unity %s boot %s compiz %s' % (sys.argv[1], run('dpkg-query', '-W', '-f', '${Version}', 'unity'), open('/proc/sys/kernel/random/boot_id').read()[:8], pid))
try:
    os.makedirs(os.path.dirname(A), exist_ok=True); open(A, 'w').write('[Desktop Entry]\nType=Application\nName=Nobody Provides\nExec=/bin/false\nDBusActivatable=true\nIcon=xterm\n')
    run('gsettings', 'set', 'com.canonical.Unity.Launcher', 'favorites', "['application://org.gnome.Mines.desktop','application://debian-xterm.desktop','application://org.test.Nobody.desktop','unity://running-apps']"); time.sleep(6)
    for n, prog, uri in ((1, 'gnome-mines', 'org.gnome.Mines.desktop'), (2, 'xterm', 'debian-xterm.desktop')):
        t = launcher(n); time.sleep(8); say('all fields, %s: %s' % (uri, raw(t, uri))); close(prog)
    t = launcher(3); time.sleep(9); say('R4 a D-Bus program nobody provides, started: %s' % raw(t, 'org.test.Nobody.desktop'))
    open(os.path.expanduser('~/Zebrafile.txt'), 'w').write('x'); G = ('gnome-text-editor', 'org.gnome.TextEditor.desktop')
    say('R8 default for text files: %s' % run('xdg-mime', 'query', 'default', 'text/plain'))
    t = dash('Zebrafile'); time.sleep(9); say('R8 a file opened from the Dash: %s' % [x for x in events(t) if x[1] == 1]); say('  windows named Zebrafile: %d' % len(run('xdotool', 'search', '--name', 'Zebrafile').split()))
    run('xdotool', 'key', 'Escape'); time.sleep(1); run('xdotool', 'key', 'super+a'); time.sleep(5); S.run(['gnome-screenshot', '-f', D + sys.argv[1] + '-dash.png'], stderr=S.DEVNULL); run('xdotool', 'key', 'Escape')
finally:
    S.run(['gsettings', 'set', 'com.canonical.Unity.Launcher', 'favorites', old]); os.path.exists(A) and os.unlink(A); say('compiz %s' % run('pgrep', '-x', 'compiz')); say('END')
