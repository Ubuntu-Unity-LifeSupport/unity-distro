#!/usr/bin/python3
# tap.py TAG N [LENGTHS] - test machine, as mike, session unlocked, desktop focused, no window open
# (UNITY-20261225-008): the plain Super tap. N taps for each length (default 0.08 and 0.15 s between the press and the
# release as the script asks; the keyboard adds about 30 ms), in turn; 1.5 s later a screenshot TAG-LEN-K.png; Escape
# twice; 3 s of rest. One line per tap with clock values (for count.bt, when it runs).
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; n = int(sys.argv[2]); lens = sys.argv[3].split(',') if len(sys.argv) > 3 else ['0.08', '0.15']
def now(): return '%d %d' % (time.clock_gettime_ns(time.CLOCK_MONOTONIC), time.clock_gettime_ns(time.CLOCK_BOOTTIME))
def clients(): return [w[2:] for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))]
print('%s unity %s; tracer %s; windows %s; load %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout, subprocess.run(['pidof', 'bpftrace'], capture_output=True, text=True).stdout.strip() or 'no', clients(), open('/proc/loadavg').read().split()[0]), flush=True)
kb.key('esc'); time.sleep(2); kb.shot('%s-ref' % tag); i = 0
for k in range(n):
    for d in lens:
        i += 1; t0 = now(); kb.key('down:super', 'sleep:' + d, 'up:super'); t1 = now(); time.sleep(1.5); kb.shot('%s-%s-%d' % (tag, d, k + 1))
        kb.key('esc'); time.sleep(0.5); kb.key('esc'); time.sleep(3)
        print('cycle %3d to TAP/%s delay %s layout us press between %s and %s' % (i, d, d, t0, t1), flush=True)
