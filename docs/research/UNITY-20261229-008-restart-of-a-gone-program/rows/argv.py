#!/usr/bin/python3
# argv.py - target, session of mike (UNITY-20261230-002): raw Exec lines as people write them; what a program really gets when systemd
# starts the generated unit, against what GLib (cinnamon-session) makes of the line. Marks where the rule of the design says "keep".
import json, os, subprocess, sys, time
import gi
from gi.repository import GLib
H = os.path.expanduser('~'); A = H + '/.config/autostart'; P = H + '/p4/argv8'; OUT = H + '/p4/argv8.out'
if len(sys.argv) > 1 and sys.argv[1] == 'self':
    open(OUT, 'a').write(json.dumps(sys.argv[2:]) + '\n'); sys.exit()
RAW = [r'X a b', r'X "a  b"', r"X 'a  b'", r'X "a \"b\" c"', r'X "a \\"b\\" c"', r"X 'a \"b\"'", r"X 'a \\"+r'"b\\"'+r"'", r'X $HOME', r'X "$HOME"', r"X '$HOME'",
       r'X "\$HOME"', r'X "\\$HOME"', r'X `date`', r'X "\\`date\\`"', r'X a\\b', r'X a\\ b', r'X "a\\\\b"', r"X 'a\\b'", r'X "a\\nb"', r'X a#b', r'X #a', r'X "#a"',
       r'X +%H', r'X +%%H', r'X 100%', r'X 100%%', r'X ~/x', r'X "~/x"', r'X *', r'X "a;b"', r'X ; b', r'X "" b', 'X "Рабочий стол"', r'X a=b', r'X "it' + "'" + r's"', r'X {a}', r'X "$$"', r'X -- -x']
open(P, 'w').write('#!/bin/sh\nexec /usr/bin/python3 %s self "$@"\n' % os.path.abspath(__file__)); os.chmod(P, 0o755)
os.makedirs(A, exist_ok=True)
for i, e in enumerate(RAW):
    open(A + '/zz%02d.desktop' % i, 'w').write('[Desktop Entry]\nType=Application\nName=zz%d\nExec=%s%s\n' % (i, P, e[1:]))
subprocess.run(['systemctl', '--user', 'daemon-reload'])
bad = 0
for i, e in enumerate(RAW):
    k = GLib.KeyFile(); f = A + '/zz%02d.desktop' % i
    try:
        k.load_from_file(f, 0); s = k.get_string('Desktop Entry', 'Exec'); g = GLib.shell_parse_argv(s)[1][1:]
    except GLib.Error as x:
        g = 'refused: ' + x.message[:50]
    if os.path.exists(OUT): os.remove(OUT)
    subprocess.run(['systemctl', '--user', 'start', 'app-zz%02d@autostart.service' % i], capture_output=True); time.sleep(0.35)
    r = [json.loads(l) for l in open(OUT)] if os.path.exists(OUT) else []
    sd = r[0] if r else 'not started'
    keep = isinstance(g, list) and any(c in a for a in g for c in '$`\\')
    gx = [a.replace('%%', '%') for a in g] if isinstance(g, list) else g
    same = sd == gx; bad += same == keep
    print('%s %-22s GLib %-28r systemd %-28r rule: %s' % ('  ' if same else '!=', e, gx, sd, 'keep' if keep else 'systemd'), '' if same != keep else '   <-- RULE WRONG')
    os.remove(f)
subprocess.run(['systemctl', '--user', 'daemon-reload'])
for p in (P, OUT):
    if os.path.exists(p): os.remove(p)
print('rule wrong in', bad, 'of', len(RAW))
