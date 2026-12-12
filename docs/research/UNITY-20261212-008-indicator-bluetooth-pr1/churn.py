#!/usr/bin/python3
"""churn.py SECONDS RATE N RSS_LIMIT_KB MIN_AVAIL_KB - UNITY-20261212-008 scan churn against the dbusmock bluez5 mock.

Run as root on target2 while the mock owns org.bluez. For SECONDS it sends RATE Device1 updates per second, spread
over the first N unpaired devices (dev_AA_BB_CC_00_*), in the shapes BlueZ uses during a scan:
  - RSSI alone;
  - RSSI with ManufacturerData;
  - Name and Alias set to their current value;
  - an invalidated-only PropertiesChanged for RSSI (sent with the mock's EmitSignal).
Every 5 s one scan device is added and the one added before it removed. Prints what it sent. Aborts when
unity-panel-service's RSS exceeds RSS_LIMIT_KB or MemAvailable drops below MIN_AVAIL_KB.
"""
import random
import subprocess
import sys
import time

import dbus

secs, rate, n, rss_limit, min_avail = (int(a) for a in sys.argv[1:6])
bus = dbus.SystemBus()
MOCK = "org.freedesktop.DBus.Mock"


def dev_path(i, prefix="00"):
    return "/org/bluez/hci0/dev_AA_BB_CC_%s_%02X_%02X" % (prefix, i // 256, i % 256)


def mock_iface(path):
    return dbus.Interface(bus.get_object("org.bluez", path), MOCK)


def rss_kb(name):
    try:
        pid = subprocess.run(["pidof", name], capture_output=True, text=True).stdout.split()[0]
        for line in open(f"/proc/{pid}/status"):
            if line.startswith("VmRSS:"):
                return int(line.split()[1])
    except (IndexError, OSError):
        return -1
    return -1


def mem_avail_kb():
    for line in open("/proc/meminfo"):
        if line.startswith("MemAvailable:"):
            return int(line.split()[1])
    return -1


bluez_mock = dbus.Interface(bus.get_object("org.bluez", "/org/bluez"), "org.bluez.Mock")
adapter = dbus.Interface(bus.get_object("org.bluez", "/org/bluez/hci0"), "org.bluez.Adapter1")
sent = {"rssi": 0, "rssi+manufacturer": 0, "name+alias same": 0, "invalidated rssi": 0, "added": 0, "removed": 0}
aborted = ""
t0 = time.monotonic()
k = 0
last_added = None
while time.monotonic() - t0 < secs:
    tick = time.monotonic()
    for _ in range(rate):
        i = random.randint(1, n)
        obj = mock_iface(dev_path(i))
        kind = random.random()
        if kind < 0.6:
            obj.UpdateProperties("org.bluez.Device1", dbus.Dictionary({"RSSI": dbus.Int16(-random.randint(40, 90))}, signature="sv"))
            sent["rssi"] += 1
        elif kind < 0.8:
            md = dbus.Dictionary({dbus.UInt16(0x004C): dbus.Array([dbus.Byte(random.randint(0, 255)) for _ in range(8)], signature="y", variant_level=1)}, signature="qv", variant_level=1)
            obj.UpdateProperties("org.bluez.Device1", dbus.Dictionary({"RSSI": dbus.Int16(-random.randint(40, 90)), "ManufacturerData": md}, signature="sv"))
            sent["rssi+manufacturer"] += 1
        elif kind < 0.9:
            name = "scan-%d" % i
            obj.UpdateProperties("org.bluez.Device1", dbus.Dictionary({"Name": dbus.String(name), "Alias": dbus.String(name)}, signature="sv"))
            sent["name+alias same"] += 1
        else:
            obj.EmitSignal("org.freedesktop.DBus.Properties", "PropertiesChanged", "sa{sv}as",
                           dbus.Array(["org.bluez.Device1", dbus.Dictionary({}, signature="sv"), dbus.Array(["RSSI"], signature="s")], signature="v"))
            sent["invalidated rssi"] += 1
    if int(time.monotonic() - t0) % 5 == 0 and int(time.monotonic() - t0) // 5 != k:
        k = int(time.monotonic() - t0) // 5
        addr = "AA:BB:CC:01:%02X:%02X" % (k // 256, k % 256)
        bluez_mock.AddDevice("hci0", addr, "scan-new-%d" % k)
        sent["added"] += 1
        if last_added:
            adapter.RemoveDevice(dbus.ObjectPath(last_added))
            sent["removed"] += 1
        last_added = dev_path(k, "01")
    r, a = rss_kb("unity-panel-service"), mem_avail_kb()
    if (rss_limit and r > rss_limit) or (min_avail and 0 < a < min_avail):
        aborted = f"aborted at {time.monotonic() - t0:.0f} s: unity-panel-service RSS {r} kB, MemAvailable {a} kB"
        break
    time.sleep(max(0.0, 1.0 - (time.monotonic() - tick)))
print("  churn.py sent: " + ", ".join(f"{k} {v}" for k, v in sent.items()) + f"; ran {time.monotonic() - t0:.0f} s")
if aborted:
    print("  " + aborted)
