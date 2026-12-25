#!/usr/bin/python3
# testplayer.py - test machine, as mike: a small ordinary MPRIS player (org.mpris.MediaPlayer2.p1223player) with the
# Playlists interface. Starts with 2 playlists; on SIGUSR1 adds one and emits the standard PropertiesChanged for
# PlaylistCount. On SIGUSR2 drops all playlists. Quits on SIGTERM. For UNITY-20261223-002 (does the sound menu follow a player's playlists?).
import signal, sys
import gi
gi.require_version('Gio', '2.0')
from gi.repository import Gio, GLib
XML = '''<node>
 <interface name="org.mpris.MediaPlayer2">
  <method name="Raise"/><method name="Quit"/>
  <property name="CanQuit" type="b" access="read"/><property name="CanRaise" type="b" access="read"/>
  <property name="HasTrackList" type="b" access="read"/><property name="Identity" type="s" access="read"/>
  <property name="DesktopEntry" type="s" access="read"/>
  <property name="SupportedUriSchemes" type="as" access="read"/><property name="SupportedMimeTypes" type="as" access="read"/>
 </interface>
 <interface name="org.mpris.MediaPlayer2.Player">
  <method name="Next"/><method name="Previous"/><method name="Pause"/><method name="PlayPause"/><method name="Stop"/><method name="Play"/>
  <property name="PlaybackStatus" type="s" access="read"/><property name="Metadata" type="a{sv}" access="read"/>
  <property name="CanGoNext" type="b" access="read"/><property name="CanGoPrevious" type="b" access="read"/>
  <property name="CanPlay" type="b" access="read"/><property name="CanPause" type="b" access="read"/>
  <property name="CanControl" type="b" access="read"/>
 </interface>
 <interface name="org.mpris.MediaPlayer2.Playlists">
  <method name="ActivatePlaylist"><arg name="PlaylistId" type="o" direction="in"/></method>
  <method name="GetPlaylists"><arg type="u" direction="in"/><arg type="u" direction="in"/><arg type="s" direction="in"/>
   <arg type="b" direction="in"/><arg type="a(oss)" direction="out"/></method>
  <property name="PlaylistCount" type="u" access="read"/><property name="Orderings" type="as" access="read"/>
  <property name="ActivePlaylist" type="(b(oss))" access="read"/>
 </interface>
</node>'''
lists = [('/p1223/list/1', 'Test list 1', ''), ('/p1223/list/2', 'Test list 2', '')]
P = {'org.mpris.MediaPlayer2': lambda: dict(CanQuit=GLib.Variant('b', True), CanRaise=GLib.Variant('b', False), HasTrackList=GLib.Variant('b', False),
        Identity=GLib.Variant('s', 'p1223 test player'), DesktopEntry=GLib.Variant('s', 'p1223player'),
        SupportedUriSchemes=GLib.Variant('as', []), SupportedMimeTypes=GLib.Variant('as', [])),
     'org.mpris.MediaPlayer2.Player': lambda: dict(PlaybackStatus=GLib.Variant('s', 'Stopped'), Metadata=GLib.Variant('a{sv}', {}),
        CanGoNext=GLib.Variant('b', False), CanGoPrevious=GLib.Variant('b', False), CanPlay=GLib.Variant('b', True),
        CanPause=GLib.Variant('b', True), CanControl=GLib.Variant('b', True)),
     'org.mpris.MediaPlayer2.Playlists': lambda: dict(PlaylistCount=GLib.Variant('u', len(lists)), Orderings=GLib.Variant('as', ['Alphabetical']),
        ActivePlaylist=GLib.Variant('(b(oss))', (False, ('/', '', ''))))}
loop = GLib.MainLoop(); bus = Gio.bus_get_sync(Gio.BusType.SESSION)
def call(conn, sender, path, iface, method, params, inv):
    if method == 'GetPlaylists': inv.return_value(GLib.Variant('(a(oss))', (lists,)))
    elif method == 'Quit': inv.return_value(None); loop.quit()
    else: inv.return_value(None)
def get(conn, sender, path, iface, prop): return P[iface]()[prop]
for i in Gio.DBusNodeInfo.new_for_xml(XML).interfaces: bus.register_object('/org/mpris/MediaPlayer2', i, call, get, None)
def add():
    lists.append(('/p1223/list/%d' % (len(lists) + 1), 'Test list %d' % (len(lists) + 1), ''))
    bus.emit_signal(None, '/org/mpris/MediaPlayer2', 'org.freedesktop.DBus.Properties', 'PropertiesChanged',
                    GLib.Variant('(sa{sv}as)', ('org.mpris.MediaPlayer2.Playlists', {'PlaylistCount': GLib.Variant('u', len(lists))}, [])))
    print('playlists now', len(lists), flush=True); return True
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGUSR1, add)
def none():
    lists.clear()
    bus.emit_signal(None, '/org/mpris/MediaPlayer2', 'org.freedesktop.DBus.Properties', 'PropertiesChanged',
                    GLib.Variant('(sa{sv}as)', ('org.mpris.MediaPlayer2.Playlists', {'PlaylistCount': GLib.Variant('u', 0)}, [])))
    print('playlists now 0', flush=True); return True
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGUSR2, none)
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, lambda: loop.quit())
Gio.bus_own_name_on_connection(bus, 'org.mpris.MediaPlayer2.p1223player', Gio.BusNameOwnerFlags.NONE, None, lambda *a: loop.quit())
print('test player on the bus, playlists', len(lists), flush=True); loop.run()
