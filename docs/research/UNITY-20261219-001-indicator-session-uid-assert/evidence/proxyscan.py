# gdb python (UNITY-20261219-001): find the org.freedesktop.Accounts.User proxies in the core and print their state.
# Reads only: object path, interface, name, name owner, cached properties (Uid, SystemAccount, UserName).
import gdb, re

inf = gdb.selected_inferior()
# writable anonymous/heap ranges from the core's load segments
ranges = []
for line in gdb.execute("info files", to_string=True).splitlines():
    m = re.search(r"0x([0-9a-f]+) - 0x([0-9a-f]+) is load\w*$", line.strip())
    if m:
        lo, hi = int(m.group(1), 16), int(m.group(2), 16)
        if hi - lo < 64 * 1024 * 1024:
            ranges.append((lo, hi))

def find_all(pattern):
    hits = []
    for lo, hi in ranges:
        try:
            out = gdb.execute("find /b 0x%x, 0x%x, %s" % (lo, hi - 1, pattern), to_string=True)
        except gdb.error:
            continue
        for l in out.splitlines():
            m = re.match(r"(0x[0-9a-f]+)", l)
            if m:
                hits.append(int(m.group(1), 16))
    return hits

def bytes_pat(s, nul=True):
    return ", ".join("0x%02x" % b for b in s.encode() + (b"\0" if nul else b""))

print("ranges:", len(ranges))
paths = find_all(bytes_pat("/org/freedesktop/Accounts/User", nul=False))
print("path strings:", len(paths))
priv_t = gdb.lookup_type("GDBusProxyPrivate")
off = None
for f in priv_t.fields():
    if f.name == "object_path":
        off = f.bitpos // 8
print("offsetof(GDBusProxyPrivate, object_path) =", off)
seen = set()
for p in paths:
    s = inf.read_memory(p, 64).tobytes().split(b"\0")[0].decode(errors="replace")
    le = ", ".join("0x%02x" % b for b in p.to_bytes(8, "little"))
    for h in find_all(le)[:20]:
        base = h - off
        if base in seen:
            continue
        try:
            pv = gdb.Value(base).cast(priv_t.pointer()).dereference()
            iface = pv["interface_name"].string() if int(pv["interface_name"]) else None
        except (gdb.error, gdb.MemoryError, UnicodeDecodeError):
            continue
        if iface != "org.freedesktop.Accounts.User":
            continue
        seen.add(base)
        name = pv["name"].string() if int(pv["name"]) else None
        owner = pv["name_owner"].string() if int(pv["name_owner"]) else None
        props = int(pv["properties"])
        print("proxy priv 0x%x path %s name %s name_owner %s properties_table 0x%x" % (base, s, name, owner, props))
        if not props:
            continue
        rd = lambda a, n: int.from_bytes(inf.read_memory(a, n).tobytes(), "little")
        size, nnodes, nocc, flags = rd(props, 4), rd(props + 12, 4), rd(props + 16, 4), rd(props + 20, 4)
        keys, hashes, values = rd(props + 24, 8), rd(props + 32, 8), rd(props + 40, 8)
        print("   table size %d nnodes %d noccupied %d big_keys %d big_values %d" % (size, nnodes, nocc, flags & 1, (flags >> 1) & 1))
        if size > 4096:
            continue
        ks = 8 if flags & 1 else 4
        vs = 8 if flags & 2 else 4
        for i in range(size):
            if rd(hashes + 4 * i, 4) < 2:
                continue
            k = rd(keys + ks * i, ks)
            v = rd(values + vs * i, vs)
            try:
                kn = inf.read_memory(k, 48).tobytes().split(b"\0")[0].decode()
            except Exception:
                kn = "?"
            if kn in ("Uid", "SystemAccount", "UserName", "LocalAccount"):
                try:
                    txt = gdb.execute("print (char*)0", to_string=True) and str(gdb.parse_and_eval("*(struct _GVariant*)0x%x" % v))
                except gdb.error as e:
                    txt = "no GVariant type: %s; raw %s" % (str(e)[:40], inf.read_memory(v, 64).tobytes().hex())
                print("   %s -> 0x%x %s" % (kn, v, txt[:400]))
