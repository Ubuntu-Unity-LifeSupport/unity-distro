#!/usr/bin/python3
# paparse.py KIND NAME: list port names of sink/source NAME, or (KIND=cards) profile names of the first card, from `pactl list` text
import subprocess, sys
kind, name = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 else None)
txt = subprocess.run(['pactl', 'list', kind], capture_output=True, text=True).stdout.split('\n')
cur, block, first = None, None, True
for l in txt:
    s = l.strip()
    if not l.startswith('\t') and l:
        if kind == 'cards' and cur is not None:
            break
        cur = None
    if l.startswith('\tName: '):
        cur = l.split(': ', 1)[1]
    if l.startswith('\t') and not l.startswith('\t\t'):
        block = s.rstrip(':') if s.endswith(':') else None
    elif l.startswith('\t\t') and not l.startswith('\t\t\t') and ': ' in s:
        key = s.split(': ', 1)[0]
        if kind == 'cards' and block == 'Profiles' and 'available: no' not in s:
            print(key)
        elif kind != 'cards' and block == 'Ports' and cur == name:
            print(key)
