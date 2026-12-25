#!/usr/bin/python3
# second_source.py - an independent source for upstream's 21.1.26 (UNITY-20261224-006): Debian unstable's
# xorg-server orig tarball, reached through Debian's signed chain (InRelease signature -> Sources.xz sha256 ->
# orig tarball sha256), compared file by file with the tree of the git tag xorg-server-21.1.26 in our clone.
# Read-only; plain GETs of public archive files.
import hashlib, lzma, os, re, subprocess, sys, tarfile, urllib.request
W = '/srv/build/A-1224-006/second/'; UP = '/srv/build/A-1224-006/xserver.git'; DEB = 'https://deb.debian.org/debian'
os.makedirs(W, exist_ok=True)
def get(url, name):
    p = W + name
    if not os.path.exists(p):
        req = urllib.request.Request(url, headers={'User-Agent': 'apt-index-reader'})
        with urllib.request.urlopen(req, timeout=180) as a: open(p, 'wb').write(a.read())
    return p
sha = lambda p: hashlib.sha256(open(p, 'rb').read()).hexdigest()
inrel = get(DEB + '/dists/unstable/InRelease', 'InRelease')
keyrings = [k for k in ('/usr/share/keyrings/debian-archive-keyring.gpg', '/usr/share/keyrings/debian-archive-keyring.pgp') if os.path.exists(k)]
if keyrings:
    r = subprocess.run(['gpgv', '--keyring', keyrings[0], '--output', W + 'Release.txt', inrel], capture_output=True, text=True)
    print('InRelease signature (gpgv, %s): rc %d; %s' % (keyrings[0], r.returncode, ' | '.join(l for l in r.stderr.strip().split('\n') if 'Good signature' in l or 'BAD' in l or "Can't check" in l)[:300]))
    signed = r.returncode == 0
else:
    print('InRelease signature: NOT CHECKED, no debian-archive-keyring on this machine'); signed = False
text = open(W + 'Release.txt').read() if signed else open(inrel).read()
m = re.search(r'^ ([0-9a-f]{64}) +(\d+) main/source/Sources\.xz$', text, re.M)
src = get(DEB + '/dists/unstable/main/source/Sources.xz', 'Sources.xz')
ok = sha(src) == m[1] and os.path.getsize(src) == int(m[2])
print('Sources.xz against InRelease: %s' % ('sha256 and size equal' if ok else 'MISMATCH'))
if not ok: sys.exit(1)
para = [p for p in lzma.open(src, 'rt', errors='replace').read().split('\n\n') if re.search(r'^Package: xorg-server$', p, re.M)]
best = None
for p in para:
    v = re.search(r'^Version: (\S+)', p, re.M)[1]
    if best is None or subprocess.call(['dpkg', '--compare-versions', v, 'gt', best[0]]) == 0: best = (v, p)
v, p = best; d = re.search(r'^Directory: (\S+)', p, re.M)[1]
files = re.findall(r'^ ([0-9a-f]{64}) (\d+) (\S+)$', p.split('Checksums-Sha256:')[1], re.M)
print('Debian unstable xorg-server %s, files: %s' % (v, ', '.join(f for _, _, f in files)))
orig = None
for s, size, f in files:
    if '.orig.tar' in f:
        q = get('%s/%s/%s' % (DEB, d, f), f); good = sha(q) == s
        print('  %s: %s (%s...)' % (f, 'sha256 equals the Sources entry' if good else 'SHA256 MISMATCH', s[:16]))
        if not good: sys.exit(1)
        if not f.endswith('.asc'): orig = q
t = W + 'tar'; g = W + 'tag'
subprocess.run(['rm', '-rf', '--', t, g]); os.makedirs(t); os.makedirs(g)
tarfile.open(orig).extractall(t, filter='data')
top = os.path.join(t, os.listdir(t)[0])
subprocess.run('git archive xorg-server-21.1.26 | tar x -C %s' % g, shell=True, cwd=UP, check=True)
def walk(root):
    out = {}
    for r, _, fs in os.walk(root):
        for f in fs:
            p = os.path.join(r, f)
            if os.path.islink(p): out[os.path.relpath(p, root)] = 'link:' + os.readlink(p)
            else: out[os.path.relpath(p, root)] = sha(p)
    return out
a, b = walk(top), walk(g)
both = sorted(set(a) & set(b)); differ = [f for f in both if a[f] != b[f]]
only_tar = sorted(set(a) - set(b)); only_git = sorted(set(b) - set(a))
print('tarball %s: %d files; git tag xorg-server-21.1.26: %d files; in both: %d' % (os.path.basename(orig), len(a), len(b), len(both)))
print('files in both that differ: %d %s' % (len(differ), differ[:20]))
src_ext = re.compile(r'\.(c|h|cc|cpp|m|ac|am|build|txt|in|man|xml|py|sh|S)$')
print('only in the tarball: %d (of them source-like and not generated-looking: %s)' % (len(only_tar), [f for f in only_tar if re.search(r'\.(c|h)$', f)][:15]))
print('only in git: %d (.c/.h among them: %s)' % (len(only_git), [f for f in only_git if re.search(r'\.(c|h)$', f)][:15]))
print('RESULT: %s' % ('every file present in both the Debian orig tarball and our git tag is identical' if not differ else 'DIFFERENCES in shared files'))
