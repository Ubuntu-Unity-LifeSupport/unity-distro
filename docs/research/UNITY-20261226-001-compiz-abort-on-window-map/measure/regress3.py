#!/usr/bin/python3
# regress3.py TAG - test machine, as mike, session unlocked (UNITY-20261226-001): two popup windows of ordinary
# programs that are mapped right after their creation. (b) a notification bubble: while it is up, every top-level
# window of the root is read for its override-redirect flag and the bubble's is printed. (m) a context menu opened
# with Shift+F10 in the editor's text area: the same reading, a picture, Escape.
import subprocess, sys, time, os, re
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]
def sh(c): return subprocess.run(c, shell=True, capture_output=True, text=True).stdout.strip()
def bg(c): subprocess.Popen(c, shell=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
def tops():
    o = {}
    for l in sh('xwininfo -root -children').splitlines():
        m = re.match(r'\s+(0x[0-9a-f]+) (.*?)\s+(\d+x\d+\+-?\d+\+-?\d+)', l)
        if m: o[m.group(1)] = (m.group(2)[:60], m.group(3))
    return o
def newwins(before, what):
    now = tops(); n = 0
    for w in now:
        if w in before: continue
        i = sh('xwininfo -id %s 2>/dev/null' % w); a = re.search(r'Map State: (\S+)', i); o = re.search(r'Override Redirect State: (\S+)', i)
        if a and a.group(1) == 'IsViewable': n += 1; print('   %s new top-level window %s %s %s: override-redirect %s, %s' % (what, w, now[w][0], now[w][1], o.group(1) if o else '?', a.group(1)), flush=True)
    if not n: print('   %s: no new viewable top-level window seen' % what, flush=True)
S = time.strftime('%Y-%m-%d %H:%M:%S')
print('%s unity %s compiz %s; start %s; compiz pid %s' % (tag, sh("dpkg-query -W -f '${Version}' unity"), sh("dpkg-query -W -f '${Version}' compiz-core"), sh('date -u +%T'), sh('pidof compiz')), flush=True)
kb.key('esc'); time.sleep(1); b = tops(); bg('notify-send regress3 "a notification bubble"'); time.sleep(1.2); newwins(b, 'bubble'); kb.shot(tag + '-bubble'); time.sleep(8)
bg('pluma'); time.sleep(6); b = tops(); kb.key('down:shift', 'f10', 'up:shift'); time.sleep(1.2); newwins(b, 'context menu'); kb.shot(tag + '-context-menu'); kb.key('esc'); time.sleep(1); kb.shot(tag + '-menu-closed')
for p in sh('pidof pluma').split(): os.kill(int(p), 15)
time.sleep(2)
print('%s end %s; compiz pid %s; abort lines in the journal: %s' % (tag, sh('date -u +%T'), sh('pidof compiz'), sh("journalctl -b --since '%s' --no-pager | grep -c 'invalid pointer'" % S)))
