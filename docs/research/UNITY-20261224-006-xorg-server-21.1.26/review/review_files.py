#!/usr/bin/python3
# review_files.py - the two mechanical files for the patch review of UNITY-20261224-006:
#   patch-table.txt  every carried patch against its upstream commit (git patch-id of both; hunks compared)
#   tree-compare.txt our patched source against upstream's xorg-server-21.1.26 tag, every differing file explained
# Read-only on the repositories; writes only the two files and a scratch directory.
import os, re, subprocess, sys
UP = '/srv/build/A-1224-006/xserver.git'
PKG = '/home/claude/work/a/unity-distro-1224-006/packages/xorg-server'
OUT = '/home/claude/work/a/1224-006/'
SCR = '/srv/build/A-1224-006/review'
def run(*a, cwd=None, inp=None):
    return subprocess.run(a, cwd=cwd, input=inp, capture_output=True, text=True, errors='replace')
def patch_id(text):
    r = run('git', 'patch-id', '--stable', inp=text).stdout.split()
    return r[0] if r else '-'
def hunks(text):
    """The +/- lines of a diff, per file, without context and headers."""
    out, cur = {}, None
    for l in text.split('\n'):
        if l.startswith('diff --git '): cur = l.split(' b/', 1)[1]; out[cur] = []
        elif l == '-- ': cur = None
        elif cur and (l.startswith('+') or l.startswith('-')) and not l.startswith('+++') and not l.startswith('---'): out[cur].append(l)
    return out

# ---- 1. patch table
rows = []; bad = 0
d = PKG + '/debian/patches/upstream-21.1.26'
series = [l.strip() for l in open(PKG + '/debian/patches/series') if l.startswith('upstream-21.1.26/')]
rng = run('git', 'rev-list', '--reverse', 'xorg-server-21.1.24..xorg-server-21.1.26', cwd=UP).stdout.split()
taken = []
for s in series:
    text = open(PKG + '/debian/patches/' + s, errors='replace').read()
    sha = re.match(r'From ([0-9a-f]{40}) ', text)[1]
    taken.append(sha)
    subj = run('git', 'log', '-1', '--format=%s', sha, cwd=UP).stdout.strip()
    body = run('git', 'log', '-1', '--format=%B', sha, cwd=UP).stdout
    cves = ' '.join(sorted(set(re.findall(r'CVE-\d{4}-\d+', body)))) or '-'
    up = run('git', 'show', '--format=', sha, cwd=UP).stdout
    same_id = patch_id(text) == patch_id(up)
    same_hunks = hunks(text) == hunks(up)
    in_range = sha in rng
    ok = same_id and same_hunks and in_range
    bad += not ok
    rows.append('%s | %s | %s | %s | patch-id %s, changed lines %s%s' % (
        s.split('/')[1][:4], sha[:9], subj[:70], cves, 'equal' if same_id else 'DIFFERENT',
        'equal' if same_hunks else 'DIFFERENT', '' if in_range else ', NOT IN THE RANGE'))
order_ok = [c for c in rng if c in taken] == taken
left = [c for c in rng if c not in taken]
with open(OUT + 'patch-table.txt', 'w') as f:
    f.write('# UNITY-20261224-006: the carried patches against their upstream commits\n')
    f.write('# Upstream: gitlab.freedesktop.org/xorg/xserver, server-21.1-branch, xorg-server-21.1.24..xorg-server-21.1.26 (%d commits).\n' % len(rng))
    f.write('# Each patch file names its commit in its first line. Compared mechanically: git patch-id --stable of the file and of\n')
    f.write('# `git show` of the commit (a hash of the diff without line numbers and whitespace), and the added/removed lines per file.\n')
    f.write('# Context lines cannot differ: the files are git format-patch output of the commits, not refreshed against our tree.\n')
    f.write('# no | commit | subject | CVE | comparison\n')
    f.write('\n'.join(rows) + '\n\n')
    f.write('%d patches; %d differ from their commit; order equals upstream order: %s\n\n' % (len(rows), bad, 'yes' if order_ok else 'NO'))
    f.write('Commits of the range not carried (%d):\n' % len(left))
    for c in left:
        f.write('  %s %s\n' % (c[:9], run('git', 'log', '-1', '--format=%s', c, cwd=UP).stdout.strip()[:90]))
print(open(OUT + 'patch-table.txt').read().split('\n\n')[-2].split('\n')[0] if False else '%d patches, %d differ, order ok %s, left out %d' % (len(rows), bad, order_ok, len(left)))

# ---- 2. tree comparison
run('rm', '-rf', '--', SCR); os.makedirs(SCR + '/ours'); os.makedirs(SCR + '/up')
t = subprocess.run('git archive HEAD | tar x -C %s/ours' % SCR, shell=True, cwd=PKG)
r = run('quilt', 'push', '-a', '-q', cwd=SCR + '/ours');
if 'ends at patch' not in (r.stdout + r.stderr) and r.returncode:
    os.environ['QUILT_PATCHES'] = 'debian/patches'
    r = run('quilt', 'push', '-a', '-q', cwd=SCR + '/ours')
subprocess.run('git archive xorg-server-21.1.26 | tar x -C %s/up' % SCR, shell=True, cwd=UP)
# which files does each explanation touch
def files_of_commits(commits):
    s = set()
    for c in commits: s |= set(run('git', 'show', '--format=', '--name-only', c, cwd=UP).stdout.split())
    return s
left_files = {c[:9]: files_of_commits([c]) for c in left}
# the earlier carry (21.1.22..21.1.24) left commits out too
old_taken = set()
for l in open(PKG + '/debian/patches/series'):
    if l.startswith('upstream-21.1.24/'):
        m = re.match(r'From ([0-9a-f]{40}) ', open(PKG + '/debian/patches/' + l.strip(), errors='replace').read())
        if m: old_taken.add(m[1])
old_rng = run('git', 'rev-list', 'xorg-server-21.1.22..xorg-server-21.1.24', cwd=UP).stdout.split()
old_left = [c for c in old_rng if c not in old_taken]
for c in old_left: left_files[c[:9] + ' (of 21.1.22..21.1.24)'] = files_of_commits([c])
print('earlier range: %d commits, %d carried with a commit id in the patch, %d not' % (len(old_rng), len(old_taken), len(old_left)))
pk = {}
for l in open(PKG + '/debian/patches/series'):
    l = l.strip()
    if not l or l.startswith('#') or l.startswith('upstream-21.1'): continue
    for m in re.findall(r'^\+\+\+ (?:[^/\s]+/)?(\S+)', open(PKG + '/debian/patches/' + l, errors='replace').read(), re.M):
        pk.setdefault(m, []).append(l)
diff = run('diff', '-rq', '-x', '.pc', '-x', 'debian', SCR + '/up', SCR + '/ours').stdout.strip().split('\n')
lines = []; unexplained = 0
for l in diff:
    if not l: continue
    if l.startswith('Only in'):
        side = 'ours' if '/ours' in l.split(':')[0] else 'upstream'
        path = (l.split(': ')[0].split('/' + ('ours' if side == 'ours' else 'up'), 1)[1].lstrip('/') + '/' + l.split(': ')[1]).lstrip('/')
        kind = 'only in ' + side
    else:
        path = l.split(' and ')[0].split('/up/', 1)[1]; kind = 'differs'
    why = []
    for c, fs in left_files.items():
        if path in fs: why.append('left-out commit ' + c)
    if path in pk: why.append('packaging patch ' + ', '.join(sorted(set(pk[path]))))
    if kind == 'only in ours':
        gen = run('git', 'ls-files', '--error-unmatch', path, cwd=PKG).returncode == 0
        intag = run('git', 'cat-file', '-e', 'xorg-server-21.1.26:' + path, cwd=UP).returncode == 0
        if gen and not intag: why.append('file of the release tarball that is not in upstream git (generated by autotools or dist)')
    if kind == 'only in upstream':
        why.append('in upstream git but not in the release tarball our source comes from' if not any('commit' in w for w in why) else '')
    why = [w for w in why if w]
    if not why: unexplained += 1
    lines.append('%-18s %-58s %s' % (kind, path, '; '.join(why) if why else 'UNEXPLAINED'))
with open(OUT + 'tree-compare.txt', 'w') as f:
    f.write('# UNITY-20261224-006: our source with the whole series applied against upstream tag xorg-server-21.1.26\n')
    f.write('# (diff -rq, debian/ and .pc left aside). Each differing path with the reason found mechanically:\n')
    f.write('# a commit of the range that we left out touches it, or one of the packaging patches of the series (Ubuntu, Debian) does.\n')
    f.write('\n'.join(lines) + '\n\n%d differing paths, %d unexplained\n' % (len(lines), unexplained))
print('%d differing paths, %d unexplained' % (len(lines), unexplained))
