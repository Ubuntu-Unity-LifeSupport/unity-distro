#!/usr/bin/python3
# fn.py FILE NAME... - print the text of the C++ functions whose definition line (at column 0 or after the return type
# line) contains NAME followed by "(", up to the closing brace at column 0.
import re, sys
L = open(sys.argv[1], errors='replace').read().split('\n')
for name in sys.argv[2:]:
    for i, l in enumerate(L):
        if re.search(r'(^|[\s:*&])' + re.escape(name) + r'\s*\(', l) and not l.startswith((' ', '\t')) and not l.rstrip().endswith(';'):
            j = i
            while j < len(L) and L[j] != '}': j += 1
            print('### ' + name); print('\n'.join(L[i:j + 1]))
