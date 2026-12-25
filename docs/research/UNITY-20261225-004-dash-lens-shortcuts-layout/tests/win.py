#!/usr/bin/python3
# win.py TAG - test machine, as mike, session unlocked (UNITY-20261223-014, reused for UNITY-20261225-004, part 1): shortcuts that need windows, with
# us and with ru active: Super+W (spread), Super+D (show desktop), the global menu by Alt+letter and F10 in a GTK3
# editor (the menus are Russian: "Файл" has its mnemonic on the key A, "Правка" on G), then Super+L and Ctrl+Alt+L
# (lock; unlocked again by typing the password). Keys by position on a uinput keyboard. Screenshots TAG-LAYOUT-row.png.
import os, subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]
def to(l):
    for i in range(3):
        if kb.group()[1] == l: return True
        kb.key('super+space'); time.sleep(1)
    return kb.group()[1] == l
def sess(): return subprocess.run("loginctl list-sessions --no-legend | awk '$3==\"mike\" && $4==\"seat0\"{print $1}'", shell=True, capture_output=True, text=True).stdout.strip()
def locked(): return subprocess.run(['loginctl', 'show-session', sess(), '-p', 'LockedHint', '--value'], capture_output=True, text=True).stdout.strip()
def vt(): return open('/sys/class/tty/tty0/active').read().strip()
def act(): return ([w for w in kb.wins() if w.startswith('*')] or ['none'])[0]
p = subprocess.Popen(['pluma', '--new-window'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(4)
t = subprocess.Popen(['gnome-terminal'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(3)
print('windows:', [w for w in kb.wins() if not any(x in w for x in ('unity-', 'Hud', 'Xdnd'))])
for lay in ('us', 'ru'):
    to(lay); time.sleep(2); kb.shot('%s-%s-ref' % (tag, lay))
    for name, keys, close in (('super_w', ['down:super', 'sleep:0.3', 'w', 'sleep:0.1', 'up:super'], ['esc']),
                              ('super_d', ['down:super', 'sleep:0.3', 'd', 'sleep:0.1', 'up:super'], ['down:super', 'sleep:0.3', 'd', 'sleep:0.1', 'up:super']),
                              ('ctrl_super_d', ['ctrl+super+d'], ['ctrl+super+d'])):
        to(lay); time.sleep(2); kb.key(*keys); time.sleep(1.5); kb.shot('%s-%s-%s' % (tag, lay, name)); print('%s | %-14s | active %s' % (lay, name, act()), flush=True)
        kb.key(*close); time.sleep(1.5)
    # the editor's menu: bring the editor to the front with alt+tab until it is active
    for i in range(3):
        if 'Pluma' in act(): break
        kb.key('alt+tab'); time.sleep(1)
    kb.shot('%s-%s-menu-ref' % (tag, lay))
    for name, keys in (('alt_a', ['alt+a']), ('alt_g', ['alt+g']), ('alt_f', ['alt+f']), ('f10', ['f10'])):
        to(lay); time.sleep(1.5); kb.key(*keys); time.sleep(1.2); kb.shot('%s-%s-%s' % (tag, lay, name)); print('%s | %-14s | active %s' % (lay, name, act()), flush=True)
        kb.key('esc'); time.sleep(0.6); kb.key('esc'); time.sleep(0.6)
for lay in ('us', 'ru'):
    for name, keys in (('super_l', ['down:super', 'sleep:0.3', 'l', 'sleep:0.1', 'up:super']), ('ctrl_alt_l', ['ctrl+alt+l'])):
        to(lay); time.sleep(2); kb.key(*keys); time.sleep(4); l = locked(); v = vt()
        print('%s | %-14s | LockedHint %s, VT %s' % (lay, name, l, v), flush=True)
        if l == 'yes':
            time.sleep(2); kb.key('type:2020', 'enter'); time.sleep(6); print('     after typing the password: LockedHint %s, VT %s, layout %s' % (locked(), vt(), kb.group()[1]), flush=True)
            if locked() == 'yes': print('STOP still locked'); sys.exit(1)
to('us'); p.terminate(); t.terminate()
for x in subprocess.run(['pidof', 'pluma', 'gnome-terminal-server'], capture_output=True, text=True).stdout.split(): os.kill(int(x), 15)
