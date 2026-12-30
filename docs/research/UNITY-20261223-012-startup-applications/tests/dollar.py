#!/usr/bin/python3
"""dollar.py make|look - target: entries whose commands hold signs that systemd's generator may change, with and without X-systemd-skip; each writes what it got"""
import os
import sys
A = os.path.expanduser('~/.config/autostart/')
S = 'python3 /home/mike/p4/argv.py '
CASES = {
    'dollar': "sh -c '" + S + "%s $HOME $(date +%%Y)'",
    'backtick': "sh -c '" + S + "%s `date +%%Y`'",
    'dquote': "sh -c '" + S + "%s \"a  b\"'",
    'plain-dollar': S + "%s '$HOME'",
    'single': "sh -c '" + S + "%s '\\\\''a  b'\\\\'''",
    'percent': S + "%s 100%% 'a  b'",
}
if sys.argv[1] == 'make':
    os.makedirs(A, exist_ok=True)
    open(os.path.expanduser('~/p4/argv.py'), 'w').write('import sys\nopen("/tmp/e-argv-" + sys.argv[1], "w").write(repr(sys.argv[2:]))\n')
    for n, c in CASES.items():
        for skip in ('', '-skip'):
            open(A + 'zz-' + n + skip + '.desktop', 'w').write(
                '[Desktop Entry]\nType=Application\nName=zz %s%s\nExec=%s\n%s' % (n, skip, c.replace('%s', n + skip, 1), 'X-systemd-skip=true\n' if skip else ''))
else:
    for n in CASES:
        for skip in ('', '-skip'):
            f = '/tmp/e-argv-' + n + skip
            print('%-20s %s' % (n + skip, open(f).read() if os.path.exists(f) else 'DID NOT RUN'))
