#!/usr/bin/python3
# ev.py NAME - guest, unlocked Unity session, UNITY-20261223-003 part B. Each start is one row: how many access events zeitgeist stored for the program, their time and actor.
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
FAV = "['application://org.gnome.Mines.desktop','application://org.gnome.Sudoku.desktop','application://debian-xterm.desktop','unity://running-apps','unity://devices']"
old = run('gsettings', 'get', 'com.canonical.Unity.Launcher', 'favorites')
say('== %s unity %s boot %s compiz %s, starts %s; blacklist at the start: %s' % (sys.argv[1], run('dpkg-query', '-W', '-f', '${Version}', 'unity'), open('/proc/sys/kernel/random/boot_id').read()[:8], pid, run('sh', '-c', 'uptime -p'), list(templates())))
run('gsettings', 'set', 'org.gnome.desktop.session', 'idle-delay', '0')
on = 0 if sys.argv[1].startswith('before') else 1
try:
    run('gsettings', 'set', 'com.canonical.Unity.Launcher', 'favorites', FAV); time.sleep(6)
    row('1 D-Bus program, Launcher', lambda: launcher(1), *M, on)
    row('2 D-Bus program, Dash', lambda: dash('mines'), *M, on, keep=True)
    row('3 the same, it runs already, Dash', lambda: dash('mines'), *M, on)
    row('4 another D-Bus program, Launcher', lambda: launcher(2), *U, on)
    row('5 ordinary program, Launcher', lambda: launcher(3), *X, 1)
    row('6 ordinary program, Dash', lambda: dash('xterm'), *X, 1)
    block('block-all', tmpl()); time.sleep(1); say('recording switched off: %s' % list(templates()))
    row('7 recording off: D-Bus program', lambda: launcher(1), *M, 0); row('8 recording off: ordinary program', lambda: launcher(3), *X, 0)
    unblock('block-all'); time.sleep(1)
    for p in (M, X): block('app-' + p[2], tmpl(actor='application://' + p[2])); block('launch-' + p[2], tmpl(subj='application://' + p[2]))
    say('two programs excluded: %s' % list(templates()))
    row('9 excluded: D-Bus program', lambda: launcher(1), *M, 0); row('10 excluded: ordinary program', lambda: launcher(3), *X, 0); row('11 not excluded, beside it', lambda: launcher(2), *U, on)
    for p in (M, X): unblock('app-' + p[2]); unblock('launch-' + p[2])
    time.sleep(1); say('blacklist again: %s' % list(templates())); row('12 allowed again', lambda: launcher(1), *M, on)
    run('systemctl', '--user', 'stop', 'zeitgeist.service'); time.sleep(1); say('zeitgeist stopped: %s' % run('systemctl', '--user', 'is-active', 'zeitgeist.service')); row('13 zeitgeist stopped: D-Bus program', lambda: launcher(1), *M, on, wait=14); say('  zeitgeist now: %s' % run('systemctl', '--user', 'is-active', 'zeitgeist.service'))
    run('systemctl', '--user', 'mask', '--runtime', 'zeitgeist.service'); run('systemctl', '--user', 'stop', 'zeitgeist.service'); time.sleep(1); t = time.time(); row('14 zeitgeist cannot start: D-Bus program', lambda: launcher(1), *M, 0, wait=14)
    j = run('journalctl', '--user', '-b', '--no-pager', '-o', 'cat', '--since', '@%d' % t); say('  journal: %s' % [l[:160] for l in j.split('\n') if 'log the launch' in l][:3])
    run('systemctl', '--user', 'unmask', '--runtime', 'zeitgeist.service'); run('systemctl', '--user', 'start', 'zeitgeist.service'); time.sleep(3); row('15 zeitgeist back', lambda: launcher(1), *M, on, wait=14)
finally:
    S.run(['gsettings', 'set', 'com.canonical.Unity.Launcher', 'favorites', old]); say('compiz %s; blacklist at the end: %s' % (run('pgrep', '-x', 'compiz'), list(templates()))); say('END')
