# brush.py - target, in the session's environment (UNITY-20261229-002): is the brush in the panel? status of the item on the bus and the entries of the panel service
import time,sys,subprocess,gi
from gi.repository import Gio,GLib
b=Gio.bus_get_sync(Gio.BusType.SESSION)
S=Gio.Settings.new('org.gnome.desktop.interface')
def call(n,p,i,m,a=None): return b.call_sync(n,p,i,m,a,None,0,5000,None).unpack()
def item():
    for n in call('org.freedesktop.DBus','/org/freedesktop/DBus','org.freedesktop.DBus','ListNames')[0]:
        if n[0]!=':': continue
        try:
            pid=call('org.freedesktop.DBus','/org/freedesktop/DBus','org.freedesktop.DBus','GetConnectionUnixProcessID',GLib.Variant('(s)',(n,)))[0]
            if b'unity-indicator-appearance' in open('/proc/%d/cmdline'%pid,'rb').read():
                return call(n,'/org/ayatana/NotificationItem/unity_indicator_appearance','org.freedesktop.DBus.Properties','Get',GLib.Variant('(ss)',('org.kde.StatusNotifierItem','Status')))[0]
        except (GLib.Error,OSError): pass
    return 'no item'
def panel():
    try: r=call('com.canonical.Unity.Panel.Service.Desktop','/com/canonical/Unity/Panel/Service','com.canonical.Unity.Panel.Service','Sync')[0]
    except GLib.Error as e: return 'panel? '+str(e)[:80]
    return 'shown' if any('unity-indicator-appearance' in str(x) and 'application' in str(x) for x in r) else 'NOT SHOWN'
def st(t,w=1.5):
    time.sleep(w); r=(item(),panel()); print('%-58s gtk %-10s icons %-14s item %-8s panel %s'%(t,S.get_string('gtk-theme'),S.get_string('icon-theme'),*r),flush=True); return r
def put(k,v): S.set_string(k,v) if v else S.reset(k); Gio.Settings.sync()
if __name__=='__main__':
    g0,i0=S.get_user_value('gtk-theme'),S.get_user_value('icon-theme'); G,I=S.get_string('gtk-theme'),S.get_string('icon-theme')
    print('user values before:',g0,i0); st('start')
    try:
        print('-- A: 20 changes of both themes as the program\'s own menu does it (light/dark)'); n=0
        for k in range(20):
            l=k%2==0; put('gtk-theme','Yaru' if l else 'Yaru-dark'); put('icon-theme','Yaru' if l else 'Yaru-dark'); time.sleep(1.5); n+=(item(),panel())!=('Active','shown')
        st('after 20'); print('missing after a change: %d of 20'%n)
        print('-- B: 20 quick changes of the icons alone, 0.2 s'); n=0
        for k in range(20): put('icon-theme','Adwaita' if k%2==0 else 'Yaru-dark'); time.sleep(.2)
        st('after 20, icons back')
        for r in (1,2,3):
            print('-- C%d: another look and back, one setting after the other'%r)
            put('icon-theme','Humanity'); st('icons to Humanity'); put('gtk-theme','Ambiance'); st('windows to Ambiance')
            put('gtk-theme','Yaru-dark'); st('windows back to Yaru-dark'); put('icon-theme','Yaru-dark'); st('icons back to Yaru-dark: ALL AS BEFORE')
            st('the same 20 s later',20)
            put('gtk-theme','Yaru'); put('gtk-theme','Yaru-dark'); st('windows to Yaru and back to Yaru-dark')
        print('-- D: the other order back'); put('icon-theme','Humanity'); put('gtk-theme','Ambiance'); st('both away'); put('icon-theme','Yaru-dark'); put('gtk-theme','Yaru-dark'); st('icons back first, then windows')
    finally:
        for k,v in (('gtk-theme',g0),('icon-theme',i0)): S.set_value(k,v) if v else S.reset(k)
        S.reset('color-scheme') if S.get_user_value('color-scheme') is None else None
        Gio.Settings.sync(); st('end, settings as before')
