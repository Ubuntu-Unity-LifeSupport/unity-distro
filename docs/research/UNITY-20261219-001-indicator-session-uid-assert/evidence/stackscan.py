# gdb python: scan the main thread's stack for return addresses into mapped code with symbols.
import gdb
gdb.execute("thread 1")
sp = int(gdb.parse_and_eval("$sp"))
inf = gdb.selected_inferior()
seen = 0
for off in range(0, 0x4000, 8):
    try:
        v = int.from_bytes(bytes(inf.read_memory(sp + off, 8)), "little")
    except gdb.MemoryError:
        break
    if v < 0x1000:
        continue
    try:
        s = gdb.execute("info symbol 0x%x" % v, to_string=True).strip()
    except gdb.error:
        continue
    if s.startswith("No symbol"):
        continue
    if any(k in s for k in ("indicator-session-service", "libglib", "libgio", "libgobject", "in section .text")):
        print("sp+0x%04x 0x%x %s" % (off, v, s))
        seen += 1
        if seen > 60:
            break
