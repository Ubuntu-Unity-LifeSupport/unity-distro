# UNITY-20261219-002: indicator-keyboard's synchronous D-Bus calls

Package: indicator-keyboard 0.0.0+19.10.20240924-0ubuntu1+unity5 (live). Outcome: DEFERRED.
Found in UNITY-20261215-006, where the stock build's stop under load took 5-51 s.

## Question

indicator-keyboard-service makes blocking D-Bus calls on its main loop. While
the peer does not answer, the service handles nothing else: not the panel's
menu, not a layout switch, not a stop request. Each call waits up to GDBus's
default timeout of 25 s. Does this show to the user in ordinary situations,
and is converting the calls to asynchronous ones worth it?

## Calls (lib/main.vala, +unity5)

| line | call | peer | when |
|---|---|---|---|
| 229 | `get_proxy_sync<IBusPanel>` | ibus-daemon (IBus bus) | an IBus input source is configured, IBus connects |
| 310 | `UnityGreeter.get_active_entry()` | unity-greeter | greeter mode only |
| 496 | `IBus.Bus.list_active_engines()` | ibus-daemon | converting input sources from an IBus configuration |
| 701 | `WindowStack.get_window_stack()` | window-stack-bridge | per-window input sources switched on, WindowStack appears |
| 925 | `KeyboardPlugin.activate_input_source()` | unity-settings-daemon | every switch of the input source |
| 1134 | `IBusPanel.activate_property()` | ibus-daemon | an IBus engine property chosen in the menu |
| 1276, 1292, 1306, 1342 | `Bus.get_proxy_sync` | unity-greeter, unity-settings-daemon, Unity, window-stack-bridge | the peer's name appears (each loads the peer's properties synchronously) |

## Measurements (target, 2026-12-20, indicator-keyboard +unity5, unity +unity24)

Every run on an active, unlocked session (VT and logind's Active and
LockedHint checked before and after each run; the idle lock switched off for
the runs and restored afterwards). Responsiveness is the time until the
service answers `org.gtk.Actions.List`. A switch is `Activate('current', n)`,
the desktop menu, or `SetState('active', n)`, the menu Unity's own lock
screen shows. A peer "stopped" is SIGSTOPped for the run. Logs: evidence/
(v2-base.log, v2-usd.log, v2-ibus.log, ikm2.sh).

| situation | desktop-menu switch | lock-screen-menu switch | restart: first answer / longest wait |
|---|---|---|---|
| all peers running | 0.09-0.10 s | 0.14 s | 0.58 s / 0.06 s |
| unity-settings-daemon stopped | 0.07 s | **25.2 s** per switch, then "Timeout was reached" | **25.4 s / 24.8 s** |
| ibus-daemon stopped (xkb-only sources) | 0.07-0.10 s | **25.1 s** per switch | 0.61 s / 0.06 s |

Stop of the service: 0.04-0.06 s in every case (no SIGTERM handler since
+unity5).

- The lock-screen-menu switch calls unity-settings-daemon's
  `ActivateInputSource` synchronously (lib/main.vala:925); with ibus-daemon
  stopped, unity-settings-daemon itself waits on IBus inside that call, so the
  indicator waits the full 25 s either way.
- The startup wait with unity-settings-daemon stopped is the proxy for it
  (lib/main.vala:1292), which loads the peer's properties synchronously when
  its name appears.
- With every peer answering, nothing waits: the desktop menu, the lock-screen
  menu and the startup are all under 0.6 s.

## Assessment

- The waits need a peer that does not answer: unity-settings-daemon or
  ibus-daemon hung. With healthy peers there is no visible effect.
- Desktop users switch input sources through the desktop menu or the
  keyboard shortcut (handled by unity-settings-daemon), neither of which
  waits on the indicator. The lock-screen menu is used only with Unity's own
  lock screen; the default locker is light-locker.
- A hung unity-settings-daemon or IBus already breaks input-source switching
  itself; the indicator waiting as well adds little for the user.
- Stop: already immediate since +unity5, which removed the 5-51 s stop seen
  on the stock build.
- The IBus calls (lines 229, 496, 1134) only run with IBus input sources; not
  measured.

Cheap defensive changes are possible: create the proxies without loading
properties (`DBusProxyFlags.DO_NOT_LOAD_PROPERTIES`; none of the interfaces
has properties) and make `activate_input_source` asynchronous. Their benefit
is limited to the hung-peer cases above.

## Outcome

DEFERRED: the waits need a peer that already hangs. The defensive change
above can go with a later indicator-keyboard upload.
