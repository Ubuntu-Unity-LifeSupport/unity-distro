#!/usr/bin/python3
# drvscan.py - read-only: fetch the Ubuntu resolute sources of every package whose binaries depend on the X server's
# input or video ABI, and search them for any use of the two xkb structures whose layout the fix of CVE-2026-93518
# changes (XkbServerMapRec, XkbClientMapRec in include/xkbstr.h). Plain GETs of public source files by package name.
import hashlib, lzma, os, re, subprocess, sys, urllib.request
W = '/srv/build/A-1224-006/drv/'
ARCH = 'https://archive.ubuntu.com/ubuntu'
os.makedirs(W + 'idx', exist_ok=True)
names = sorted({l.split('|')[0].strip() for l in open('/home/claude/work/a/1224-006/abi-dependents.txt') if l.strip()})
names = [n for n in names if n != 'xorg-server']
def get(url, dest):
    if not os.path.exists(dest):
        req = urllib.request.Request(url, headers={'User-Agent': 'apt-index-reader'})
        with urllib.request.urlopen(req, timeout=180) as a: data = a.read()
        open(dest, 'wb').write(data)
    return open(dest, 'rb').read()
best = {}
for suite in ('resolute', 'resolute-updates', 'resolute-security'):
    for comp in ('main', 'universe', 'restricted', 'multiverse'):
        try: text = lzma.decompress(get('%s/dists/%s/%s/source/Sources.xz' % (ARCH, suite, comp), W + 'idx/%s_%s.xz' % (suite, comp))).decode('utf-8', 'replace')
        except Exception as e: print('INDEX NOT READ', suite, comp, e); continue
        for para in text.split('\n\n'):
            m = re.search(r'^Package: (\S+)', para, re.M)
            if not m or m[1] not in names: continue
            v = re.search(r'^Version: (\S+)', para, re.M)[1]; d = re.search(r'^Directory: (\S+)', para, re.M)[1]
            files = re.findall(r'^ ([0-9a-f]{64}) (\d+) (\S+)$', para.split('Checksums-Sha256:')[1].split('\n\S')[0], re.M) if 'Checksums-Sha256:' in para else []
            if m[1] not in best or subprocess.call(['dpkg', '--compare-versions', v, 'gt', best[m[1]][0]]) == 0:
                best[m[1]] = (v, d, files, comp)
PAT = re.compile(r'XkbServerMap(Rec|Ptr)|XkbClientMap(Rec|Ptr)|->map->|->server->|\bXkb(Key(SymsOffset|NumSyms|SymsPtr|Sym|SymEntry|GroupInfo|GroupsWidth|GroupWidth|Type|KeyType|NumGroups|NumActions|ActionsPtr|ActionEntry|Action|HasActions|Behavior)|CMKey\w+|SMKey\w+|NumGroups|OutOfRangeGroupInfo)\b|\b(size_syms|num_syms|num_acts|size_acts|key_sym_map|key_acts|vmodmap)\b')
SRC = re.compile(r'\.(c|h|cc|cpp|cxx|hpp|m)$')
for n in names:
    if n not in best:
        print('%-36s NOT FOUND in the series\' source indexes (binary-only or another series)' % n); continue
    v, d, files, comp = best[n]
    if n.startswith('nvidia-graphics-drivers'):
        print('%-36s %s (%s): proprietary, no source to read' % (n, v, comp)); continue
    dest = W + n; os.makedirs(dest, exist_ok=True); ok = True
    for sha, size, f in files:
        try:
            data = get('%s/%s/%s' % (ARCH, d, f), dest + '/' + f)
            if hashlib.sha256(data).hexdigest() != sha: ok = False; print('   sha256 mismatch', f)
        except Exception as e: ok = False; print('   not fetched', f, e)
    dsc = [f for _, _, f in files if f.endswith('.dsc')]
    tree = dest + '/tree'
    if ok and dsc and not os.path.isdir(tree):
        r = subprocess.run(['dpkg-source', '-x', '--no-check', dsc[0], 'tree'], cwd=dest, capture_output=True, text=True)
        if r.returncode: ok = False; print('   dpkg-source failed:', r.stderr.strip()[-200:])
    if not ok:
        print('%-36s %s (%s): NOT CHECKED' % (n, v, comp)); continue
    hits = []; nfiles = 0
    for root, _, fs in os.walk(tree):
        for f in fs:
            if not SRC.search(f): continue
            nfiles += 1; p = os.path.join(root, f)
            for i, line in enumerate(open(p, errors='replace'), 1):
                if PAT.search(line): hits.append('%s:%d: %s' % (p[len(tree) + 1:], i, line.strip()[:110]))
    print('%-36s %s (%s): %d source files, %d matching lines' % (n, v, comp, nfiles, len(hits)))
    for h in hits[:40]: print('      ' + h)
    if len(hits) > 40: print('      ... %d more' % (len(hits) - 40))
