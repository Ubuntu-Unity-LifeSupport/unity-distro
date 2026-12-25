#!/usr/bin/python3
# apps.py APP [LAYOUT] - test machine, as mike, session unlocked (UNITY-20261223-014, part 1): editing shortcuts in one
# application with LAYOUT (default ru) active. Keys are key positions pressed on a uinput keyboard (keyd.py); results are
# read from the clipboard and the window list. Each step is checked with the us layout active so that the check does
# not depend on the thing tested.
import os, subprocess, sys, time
sys.path.insert(0, '/home/mike/p14'); import kb
APPS = {
 'pluma-gtk3':       (['pluma', '--new-window'], 'pluma'),
 'zenity-gtk4':      (['zenity', '--text-info', '--editable', '--title=p14 gtk4', '--width=500', '--height=300'], 'p14 gtk4'),
 'kdialog-qt6':      (['kdialog', '--title', 'p14 qt', '--textinputbox', 'p14', ''], 'p14 qt'),
 'writer':           (['soffice', '--writer', '--norestore', '--nologo'], 'Writer'),
}
app = sys.argv[1]; lay = sys.argv[2] if len(sys.argv) > 2 else 'ru'; cmd, title = APPS[app]
def active(): return [w for w in kb.wins() if w.startswith('*')]
def to(l):
    for i in range(3):
        if kb.group()[1] == l: return True
        kb.key('super+space'); time.sleep(0.8)
    return kb.group()[1] == l
def text():
    """the field's whole text, read with the us layout: select all, copy"""
    was = kb.group()[1]; to('us'); kb.setclip('SENTINEL'); kb.key('ctrl+a', 'sleep:0.2', 'ctrl+c', 'sleep:0.4'); t = kb.clip(); kb.key('end'); to(was); return t
print('== %s, layout %s; %s' % (app, lay, subprocess.run(['dpkg-query', '-W', '-f', '${Package} ${Version}', subprocess.run(['dpkg', '-S', subprocess.run(['which', cmd[0]], capture_output=True, text=True).stdout.strip()], capture_output=True, text=True).stdout.split(':')[0] or cmd[0]], capture_output=True, text=True).stdout))
before = set(kb.wins()); p = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
for i in range(60):
    time.sleep(0.5)
    if any(title.lower() in w.lower() for w in kb.wins()): break
time.sleep(3 if app != 'writer' else 6)
print('  active window:', active())
if not to('us'): print('  STOP cannot get us'); sys.exit(1)
kb.key('type:abc', 'sleep:0.3'); t0 = text(); print('  typed a,b,c keys with us: field has %r' % t0)
if not to(lay): print('  STOP cannot get', lay); sys.exit(1)
print('  layout now:', kb.group())
res = {}
kb.setclip('SENTINEL'); kb.key('ctrl+a', 'sleep:0.2', 'ctrl+c', 'sleep:0.4'); c = kb.clip(); kb.key('end')
res['Ctrl+A, Ctrl+C'] = (c == t0, 'clipboard %r' % c)
kb.setclip('SENTINEL'); to('us'); kb.key('ctrl+a'); to(lay); kb.key('ctrl+c', 'sleep:0.4'); c = kb.clip()
res['Ctrl+C (selection made with us)'] = (c == t0, 'clipboard %r' % c)
kb.setclip('SENTINEL'); kb.key('ctrl+x', 'sleep:0.4'); c = kb.clip(); left = text()
res['Ctrl+X'] = (c == t0 and left in ('', '<none>', 'SENTINEL'), 'clipboard %r, field then %r' % (c, left))
kb.setclip('xyz'); kb.key('ctrl+v', 'sleep:0.3'); t = text()
res['Ctrl+V'] = ('xyz' in (t or ''), 'field %r' % t)
kb.key('ctrl+z', 'sleep:0.3'); t2 = text()
res['Ctrl+Z'] = (t2 != t, 'field %r -> %r' % (t, t2))
w0 = kb.wins(); kb.key('ctrl+s', 'sleep:1.5'); w1 = kb.wins(); new = [w for w in w1 if w not in w0]
res['Ctrl+S'] = (bool(new) or w1 != w0, 'new window %s' % (new or 'none'))
kb.key('esc', 'sleep:0.5')
kb.key('type:abc', 'sleep:0.3'); t3 = text(); print('  a,b,c keys with %s typed: field %r' % (lay, t3))
for k, (ok, why) in res.items(): print('  %-34s %s   (%s)' % (k, 'works' if ok else 'DOES NOT', why))
to('us'); p.terminate()
try: p.wait(5)
except Exception: p.kill()
time.sleep(1)
if app == 'writer':
    for pid in subprocess.run(['pidof', 'soffice.bin'], capture_output=True, text=True).stdout.split(): os.kill(int(pid), 15)
