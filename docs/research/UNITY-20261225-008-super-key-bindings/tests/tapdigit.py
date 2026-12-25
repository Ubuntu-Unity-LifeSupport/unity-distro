#!/usr/bin/python3
# tapdigit.py TAG N - test machine, as mike, session unlocked, the settings window open and focused
# (UNITY-20261225-008, row 16): the 4th favourite is taken out of the launcher (one Super press after it, so that its
# number's key is released); then N times each: "Super, 4 after 0.05 s, both released at once" and "Super tap alone";
# a screenshot TAG-quickK.png / TAG-tapK.png 1.2 s later; the caller reads whether the Dash opened and whether "4" is
# in the window's search box. The favourites are put back at the end. No tracer.
import subprocess, sys, time
sys.path.insert(0, '/home/mike/p4'); import kb
tag = sys.argv[1]; n = int(sys.argv[2]); S = 'com.canonical.Unity.Launcher'
def gs(*a): return subprocess.run(['gsettings'] + list(a), capture_output=True, text=True).stdout.strip()
print('%s unity %s' % (tag, subprocess.run(['dpkg-query', '-W', '-f', '${Version}', 'unity'], capture_output=True, text=True).stdout), flush=True)
kb.key('esc'); time.sleep(0.5); kb.key('down:super', 'sleep:0.5', '4', 'sleep:0.1', 'up:super'); time.sleep(6)
F = gs('get', S, 'favorites'); fav = eval(F.replace('@as ', '')); apps = [f for f in fav if f.startswith('application://')]
gs('set', S, 'favorites', str([f for f in fav if f != apps[3]])); time.sleep(4); kb.key('down:super', 'sleep:0.5', 'up:super'); time.sleep(1.5); kb.key('esc'); time.sleep(0.5); kb.key('esc'); time.sleep(0.5)
def clear(): kb.key('esc'); time.sleep(0.5); kb.key('esc'); time.sleep(0.4); kb.key('backspace'); time.sleep(0.3)
for k in range(n):
    time.sleep(1); kb.key('down:super', 'sleep:0.05', '4', 'up:super'); time.sleep(1.2); kb.shot('%s-quick%d' % (tag, k + 1)); clear()
    time.sleep(1); kb.key('down:super', 'sleep:0.08', 'up:super'); time.sleep(1.2); kb.shot('%s-tap%d' % (tag, k + 1)); clear()
gs('set', S, 'favorites', F); time.sleep(3); print('favourites restored: %s' % (gs('get', S, 'favorites') == F))
