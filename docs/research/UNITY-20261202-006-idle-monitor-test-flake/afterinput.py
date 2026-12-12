# afterinput.py PID: emit ordinary input through uinput (left Shift press+release, or a 1 px mouse move), then stay
# quiet for 17 s; report the X server's wakeups after the last input event.
import fcntl, os, struct, subprocess, sys, time
pid = sys.argv[1]
UI = lambda n, v: 0x40045500 | n
fd = os.open('/dev/uinput', os.O_WRONLY)
for ev in (1, 2): fcntl.ioctl(fd, UI(100, 0), ev)
for k in (42, 0x110): fcntl.ioctl(fd, UI(101, 0), k)
for r in (0, 1): fcntl.ioctl(fd, UI(102, 0), r)
os.write(fd, struct.pack('80sHHHHi64i64i64i64i', b'a-idle-test', 3, 1, 1, 1, 0, *([0] * 256)))
fcntl.ioctl(fd, 0x5501)
time.sleep(5)
tr = subprocess.Popen(['bpftrace', '-B', 'line', '-e',
    'tracepoint:sched:sched_switch /args->next_pid == %s/ { printf("%%llu\\n", nsecs(boot)); }' % pid],
    stdout=open('/tmp/wakes.txt', 'w'), stderr=subprocess.DEVNULL)
time.sleep(4)
now = lambda: time.clock_gettime_ns(time.CLOCK_BOOTTIME)
def emit(t, c, v): os.write(fd, struct.pack('qqHHi', 0, 0, t, c, v)); os.write(fd, struct.pack('qqHHi', 0, 0, 0, 0, 0))
last = []
for i in range(20):
    if i % 2: emit(2, 0, 1 if i % 4 == 1 else -1); last.append(('mouse', now()))
    else: emit(1, 42, 1); time.sleep(.08); emit(1, 42, 0); last.append(('shift', now()))
    time.sleep(17)
tr.send_signal(2); tr.wait()
w = [int(l) for l in open('/tmp/wakes.txt') if l.strip().isdigit()]
for kind, t in last:
    a = [(x - t) / 1e6 for x in w if t < x < t + 15e9]
    late = [x for x in a if x > 5]
    print('%s: wakes within 5 ms %d, from 5 ms to 15 s %d, first of those at %s ms, last at %s ms' % (
        kind, len(a) - len(late), len(late), '%.0f' % late[0] if late else '-', '%.0f' % late[-1] if late else '-'))
