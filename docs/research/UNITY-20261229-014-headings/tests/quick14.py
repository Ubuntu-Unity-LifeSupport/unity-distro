#!/usr/bin/python3
"""quick14.py TIMES - opens the page Startup Applications (Russian, G_DEBUG=fatal-criticals), adds a command and presses "All Settings" at once, before the list scrolls;
"+" by the mouse, the two presses through the accessibility actions of the buttons; a new process each time"""
import subprocess
import sys
import time
import gi
gi.require_version('Atspi', '2.0')
from gi.repository import Atspi
Atspi.init()
SH = Atspi.StateType.SHOWING


def app():
    d = Atspi.get_desktop(0)
    for i in range(d.get_child_count()):
        a = d.get_child_at_index(i)
        if a and a.get_name() == 'unity-control-center':
            return a


def every(o, out, d=0):
    if o is None or d > 25:
        return out
    try:
        if o.get_state_set().contains(SH):
            out.append((o.get_role_name(), o.get_name(), o))
        for i in range(o.get_child_count()):
            every(o.get_child_at_index(i), out, d + 1)
    except Exception:
        pass
    return out


def one(names, roles=('push button', 'button', 'radio button', 'toggle button')):
    for _ in range(40):
        for r, n, o in every(app(), []):
            if r in roles and n in names:
                return o
        time.sleep(0.1)
    raise SystemExit('not there: %s; %s' % (names, [(r, n) for r, n, o in every(app(), []) if 'button' in r]))


for k in range(int(sys.argv[1])):
    subprocess.run(['systemd-run', '--user', '--collect', '--quiet', '--unit=quick14', '--setenv=LANGUAGE=ru', '--setenv=G_DEBUG=fatal-criticals', 'unity-control-center', 'startup'])
    time.sleep(4)
    home = one(['Все параметры'])
    subprocess.run(['sudo', '-S', '-p', '', 'python3', '/home/mike/p4/mouse.py', '294', '606'], input=b'2020\n', stdout=subprocess.DEVNULL)
    time.sleep(1)
    one(['Другая команда']).do_action(0)
    time.sleep(0.5)
    t = [o for r, n, o in every(app(), []) if r == 'text']
    t[1].set_text_contents('AA quick %d' % k)
    t[0].set_text_contents('true quick %d' % k)
    time.sleep(0.3)
    b = [o for r, n, o in every(app(), []) if 'button' in r and n == 'Добавить'][-1]
    a = time.monotonic()
    b.do_action(0)
    time.sleep(0.01 * (1 + k % 8))
    home.do_action(0)
    e = time.monotonic() - a
    time.sleep(0.6)
    w = app()
    print(k + 1, 'both presses within %.3f s; window now: %s' % (e, [w.get_child_at_index(i).get_name() for i in range(w.get_child_count())] if w else 'GONE'), flush=True)
    f = subprocess.run('grep -l "AA quick %d$" ~/.config/autostart/*' % k, shell=True, capture_output=True, text=True).stdout.strip()
    print('   file:', f or 'NONE', '; unit:', subprocess.run(['systemctl', '--user', 'is-active', 'quick14'], capture_output=True, text=True).stdout.strip(), flush=True)
    subprocess.run(['systemctl', '--user', 'stop', 'quick14'])
    time.sleep(1)
