#!/usr/bin/python3
"""end.py NAME PATTERN [TIMES] - target, as mike in the session's user: ends one program of the desktop with SIGKILL and watches who brings it back.
PATTERN: a fixed text in its command line; helpers (command lines that begin with a dynamic loader) are not taken for the program.
Prints for each time: age and parent of the ended process, helper there or not, after how long a new one runs, parent and unit of the new one."""
import os
import signal
import subprocess
import sys
import time

name, pattern = sys.argv[1], sys.argv[2]
times = int(sys.argv[3]) if len(sys.argv) > 3 else 2
WAIT = 40


def read(p):
    try:
        with open(p, 'rb') as f:
            return f.read().replace(b'\0', b' ').decode(errors='replace').strip()
    except OSError:
        return ''


def look():
    """(program pids, helper pids)"""
    prog, helper = [], []
    for d in os.listdir('/proc'):
        if not d.isdigit() or int(d) == os.getpid():
            continue
        try:
            if os.stat('/proc/' + d).st_uid != os.getuid():
                continue
        except OSError:
            continue
        c = read('/proc/%s/cmdline' % d)
        if pattern not in c or 'end.py' in c or c.startswith('bash'):
            continue
        (helper if '/ld-linux' in c.split(' ')[0] else prog).append(int(d))
    return prog, helper


def about(pid):
    st = read('/proc/%d/stat' % pid).rsplit(')', 1)[1].split()
    parent = read('/proc/%s/comm' % st[1])
    age = time.clock_gettime(time.CLOCK_BOOTTIME) - int(st[19]) / os.sysconf('SC_CLK_TCK')
    unit = read('/proc/%d/cgroup' % pid).rsplit('/', 1)[-1]
    return age, parent, unit


for n in range(times):
    prog, helper = look()
    if len(prog) != 1:
        print('%s %d: %d programs run, helpers %s' % (name, n + 1, len(prog), helper))
        break
    pid = prog[0]
    age, parent, unit = about(pid)
    print('%s %d: %s ended pid %d, age %.0f s, parent %s, helper %s, %s' % (
        name, n + 1, time.strftime('%H:%M:%S'), pid, age, parent, 'yes' if helper else 'no', unit), flush=True)
    os.kill(pid, signal.SIGKILL)
    t = time.monotonic()
    new = None
    while time.monotonic() - t < WAIT:
        now = [p for p in look()[0] if p != pid]
        if now:
            new = now[0]
            break
        time.sleep(0.1)
    if not new:
        left = [p for p in helper if os.path.exists('/proc/%d' % p)]
        state = subprocess.run(['systemctl', '--user', 'show', unit, '-p', 'ActiveState', '-p', 'NRestarts'], capture_output=True, text=True).stdout.split() if unit.endswith('.service') else ''
        print('   NOBODY in %d s; old helper still runs: %s; unit %s' % (WAIT, 'yes' if left else 'no', state), flush=True)
        break
    took = time.monotonic() - t
    time.sleep(6)
    if not os.path.exists('/proc/%d' % new):
        print('   back after %.1f s, but gone again' % took, flush=True)
        continue
    a, parent, unit = about(new)
    print('   back after %.1f s, pid %d, parent %s, %s; helper %s' % (took, new, parent, unit, 'yes' if look()[1] else 'no'), flush=True)
