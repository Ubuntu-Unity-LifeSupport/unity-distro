#!/usr/bin/python3
# modscan.py - read-only: which binary packages of Ubuntu resolute install files under usr/lib/xorg/modules
# (so are X server modules whatever their Depends say), from the archive's Contents indexes; then, for the sources
# of those not already in driver-table.txt, the same search as drvscan.py (UNITY-20261224-006, CVE-2026-93518).
import gzip, hashlib, lzma, os, re, subprocess, sys, urllib.request
W = '/srv/build/A-1224-006/drv/'; ARCH = 'https://archive.ubuntu.com/ubuntu'
def get(url, dest):
    if not os.path.exists(dest):
        req = urllib.request.Request(url, headers={'User-Agent': 'apt-index-reader'})
        with urllib.request.urlopen(req, timeout=300) as a: open(dest, 'wb').write(a.read())
    return dest
pk = {}
for suite in ('resolute', 'resolute-updates', 'resolute-security'):
    try: f = get('%s/dists/%s/Contents-amd64.gz' % (ARCH, suite), W + 'idx/Contents-%s.gz' % suite)
    except Exception as e: print('CONTENTS NOT READ', suite, e); continue
    for line in gzip.open(f, 'rt', errors='replace'):
        if line.startswith('usr/lib/xorg/modules/'):
            path, where = line.rstrip('\n').rsplit(None, 1)
            for w in where.split(','): pk.setdefault(w.split('/')[-1], set()).add(path)
print('binary packages with files under usr/lib/xorg/modules: %d' % len(pk))
# binary -> source, from the Packages indexes
src = {}
for suite in ('resolute', 'resolute-updates', 'resolute-security'):
    for comp in ('main', 'universe', 'restricted', 'multiverse'):
        try: t = lzma.open(get('%s/dists/%s/%s/binary-amd64/Packages.xz' % (ARCH, suite, comp), W + 'idx/Packages-%s-%s.xz' % (suite, comp)), 'rt', errors='replace').read()
        except Exception as e: print('PACKAGES NOT READ', suite, comp, e); continue
        for para in t.split('\n\n'):
            m = re.search(r'^Package: (\S+)', para, re.M)
            if m and m[1] in pk:
                s = re.search(r'^Source: (\S+)', para, re.M); src[m[1]] = (s[1] if s else m[1], comp)
known = {l.split()[0] for l in open('/home/claude/work/a/1224-006/drvscan.txt') if l and l[0].isalpha() and '(' in l} | {'xorg-server'}
by_src = {}
for b in sorted(pk): by_src.setdefault(src.get(b, ('?' + b, '?'))[0], []).append(b)
for s in sorted(by_src): print('  %-34s %s %s' % (s, 'already in the table' if s in known else 'NEW', ' '.join(by_src[s])[:120]))
new = [s for s in sorted(by_src) if s not in known and not s.startswith('?')]
open('/home/claude/work/a/1224-006/abi-dependents-extra.txt', 'w').write(''.join('%s | from Contents\n' % s for s in new))
print('new sources to search:', new)
