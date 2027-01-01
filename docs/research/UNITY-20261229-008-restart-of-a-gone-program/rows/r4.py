#!/usr/bin/python3
# r4.py put [few] | check TAG | clean - target, as mike with the session's environment (UNITY-20261230-002, row R4): raw Exec lines as
# autostart entries of a real login; each must run exactly once, with the arguments GLib reads (for ~/ and # those of systemd)
import glob, json, os, subprocess, sys
import gi
from gi.repository import GLib
H = os.path.expanduser('~'); A = H + '/.config/autostart'; P = H + '/p4/argv8'; OUT = H + '/p4/argv8.out'; E = '/etc/xdg/autostart'
if sys.argv[1] == 'self':
    par = open('/proc/%d/comm' % os.getppid()).read().strip(); cg = open('/proc/self/cgroup').read().strip().rsplit('/', 1)[1]
    open(OUT, 'a').write(json.dumps([sys.argv[2], sys.argv[3:], par, cg]) + '\n'); sys.exit()
RAW = [r'X a b', r'X "a  b"', r"X 'a  b'", r'X "a \\"b\\" c"', r"X 'a \\"+'"b'+r'\\"'+"'", r'X $HOME', r'X "$HOME"', r"X '$HOME'",
       r'X "\\$HOME"', r'X `date`', r'X "\\`date\\`"', r'X a\\b', r'X a\\ b', r'X "a\\\\b"', r"X 'a\\b'", r'X "a\\nb"', r'X a#b', r'X #a', r'X "#a"',
       r'X 100%%', r'X ~/x', r'X *', r'X "a;b"', r'X ; b', r'X "" b', 'X "Рабочий стол"', r'X a=b', r'X "$$"', r'X -- -x']
SYS = {17: ['#a'], 20: [H + '/x']}
def entry(n, tail, more=''):
    return '[Desktop Entry]\nType=Application\nName=%s\nExec=%s %s%s\n%s' % (n, P, n, tail, more)
def sudo(*c, **k): subprocess.run(['sudo', '-S', '-p', ''] + list(c), input='2020\n' + k.get('data', ''), text=True, stdout=subprocess.DEVNULL)
def glib(f):
    k = GLib.KeyFile(); k.load_from_file(f, 0); return [a.replace('%%', '%') for a in GLib.shell_parse_argv(k.get_string('Desktop Entry', 'Exec'))[1][2:]]
if sys.argv[1] == 'put':
    few = len(sys.argv) > 2
    open(P, 'w').write('#!/bin/sh\nexec /usr/bin/python3 %s self "$@"\n' % os.path.abspath(__file__)); os.chmod(P, 0o755); os.makedirs(A, exist_ok=True)
    for i, e in enumerate(RAW):
        if not few or i in (0, 6, 8): open(A + '/zz%02d.desktop' % i, 'w').write(entry('zz%02d' % i, e[1:]))
    if not few:
        open(A + '/zzgnome.desktop', 'w').write(entry('zzgnome', ' $HOME', 'OnlyShowIn=GNOME;\n'))
        open(A + '/zzphase.desktop', 'w').write(entry('zzphase', ' $HOME', 'X-GNOME-Autostart-Phase=Panel\n'))
        for n, s, u in (('zzover1', ' plain', ' $user'), ('zzover2', ' $system', ' plain')):
            open('/tmp/%s' % n, 'w').write(entry(n, s)); sudo('install', '-m', '644', '/tmp/%s' % n, '%s/%s.desktop' % (E, n)); open('%s/%s.desktop' % (A, n), 'w').write(entry(n, u))
    if os.path.exists(OUT): os.remove(OUT)
elif sys.argv[1] == 'check':
    R = {}
    for l in open(OUT) if os.path.exists(OUT) else []:
        n, a, p, cg = json.loads(l); R.setdefault(n, []).append((a, p, cg))
    good = 0; F = sorted(glob.glob(A + '/zz*.desktop'))
    for f in F:
        n = os.path.basename(f)[:-8]; want = glib(f); r = R.get(n, [])
        if n[2:].isdigit() and int(n[2:]) in SYS: want = SYS[int(n[2:])]
        ok = not r if n in ('zzgnome', 'zzphase') else len(r) == 1 and r[0][0] == want
        good += ok
        print('%s %-8s ran %d; want %r got %r by %s' % ('  ' if ok else '!!', n, len(r), want, [x[0] for x in r], ','.join('systemd' if x[2].startswith('app-') else x[2] for x in r)))
    print(sys.argv[2], 'right: %d of %d' % (good, len(F)))
else:
    for f in glob.glob(A + '/zz*.desktop') + [P, OUT]:
        if os.path.exists(f): os.remove(f)
    for n in ('zzover1', 'zzover2'): sudo('rm', '-f', '%s/%s.desktop' % (E, n))
