#!/usr/bin/python3
"""cats.py DIR - the three headings in every catalogue of the built package, read with msgunfmt; two equal ones in a language are the danger"""
import glob, re, subprocess, sys
W = ('Personal', 'Hardware', 'System')
n = {w: 0 for w in W}
bad = []
fs = sorted(glob.glob(sys.argv[1] + '/usr/share/locale/*/LC_MESSAGES/unity-control-center.mo'))
for f in fs:
    l = f.split('/')[-3]
    o = subprocess.run(['msgunfmt', '--no-wrap', f], capture_output=True, text=True, check=True).stdout
    t = []
    for w in W:
        m = re.search(r'(?:^|\n)\nmsgid "%s"\nmsgstr "(.*)"' % w, o)
        t.append(m.group(1) if m else w)
        n[w] += bool(m)
    if len(set(t)) < 3:
        bad.append((l, t))
    if t[0] != W[0] or t[1] != W[1]:
        print(l, t)
print(len(fs), 'catalogues; translated:', n, '; two equal:', bad)
