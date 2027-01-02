# px.py OLD NEW - two unpacked packages: are the pictures that differ equal point by point? GdkPixbuf reads them
import os, sys, gi
gi.require_version('GdkPixbuf', '2.0')
from gi.repository import GdkPixbuf
o, n = sys.argv[1:3]
def px(f):
    p = GdkPixbuf.Pixbuf.new_from_file(f)
    p = p if p.get_has_alpha() else p.add_alpha(False, 0, 0, 0)
    w, h, r, b = p.get_width(), p.get_height(), p.get_rowstride(), p.get_pixels()
    return w, h, [bytes(b[y * r + x * 4:y * r + x * 4 + 4]) for y in range(h) for x in range(w)]
for d, _, fs in os.walk(o):
    for f in fs:
        a = os.path.join(d, f); b = a.replace(o, n, 1)
        if not f.endswith('.png') or open(a, 'rb').read() == open(b, 'rb').read(): continue
        A, B = px(a), px(b)
        bad = sum(1 for x, y in zip(A[2], B[2]) if x != y and (x[3] or y[3]))
        print(a[len(o):], A[:2], 'size equal' if A[:2] == B[:2] else 'SIZE DIFFERS', 'visible points that differ:', bad, ' bytes', os.path.getsize(a), os.path.getsize(b))
