# cold.sh - target, as mike over ssh, after a cold start: how long from Activate until Nemo has its interface; nothing is emptied, no EmptyTrash is sent
cd ~/p4; export LC_ALL=C.UTF-8
until ps -C compiz -o pid= > /dev/null; do sleep 1; done; U=$(cut -d' ' -f1 /proc/uptime)
bash s.sh python3 - <<'P'
import time,gi
gi.require_version('Gio','2.0')
from gi.repository import Gio,GLib
import subprocess
b=Gio.bus_get_sync(Gio.BusType.SESSION)
run=subprocess.run(['ps','-C','nemo','-o','pid='],capture_output=True,text=True).stdout.split()
t=time.monotonic()
b.call('org.Nemo','/org/Nemo','org.freedesktop.Application','Activate',GLib.Variant('(a{sv})',({},)),None,0,60000,None,None)
n=0
while time.monotonic()-t<60:
    GLib.MainContext.default().iteration(False)
    try:
        o=b.call_sync('org.freedesktop.DBus','/org/freedesktop/DBus','org.freedesktop.DBus','GetNameOwner',GLib.Variant('(s)',('org.Nemo',)),None,0,-1,None).unpack()[0]
        b.call_sync(o,'/org/Nemo','org.freedesktop.DBus.Properties','GetAll',GLib.Variant('(s)',('org.Nemo.FileOperations',)),None,Gio.DBusCallFlags.NO_AUTO_START,-1,None)
        print('nemo running before: %s; interface after %.2f s, %d questions in vain'%(bool(run),time.monotonic()-t,n)); break
    except GLib.Error: n+=1; time.sleep(.1)
else: print('no interface within 60 s')
P
echo "  compiz seen at $U s after the boot; now $(cut -d' ' -f1 /proc/uptime) s; io $(head -1 /proc/pressure/io)"
