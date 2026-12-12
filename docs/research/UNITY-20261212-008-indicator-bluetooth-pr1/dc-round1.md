# Design Challenger round 1: indicator-bluetooth PR #1 (2026-12-12)

Verdict: **APPROVE**. No blocking defect in src/. Independent subagent; summary of its report.

It read all of src/ at pr-1 and the python3-dbusmock 0.38.1 bluez5 template, generated C with valac 0.56.18 (no package
build), and checked the generated code for the property filter, get_devices, device_removed, the hash-table destroy
functions and the closure block. Nothing was run on target2.

## Findings

1. **bt.sh could not measure memory (blocking for the evidence).** `rss()` used `pgrep -x`, which matches only 15
   characters of the process name; indicator-bluetooth-service (27) and unity-panel-service (19) never match.
2. **Change 3 also stops an action leak.** desktop.vala:91-125 creates a `desktop-device-<id>-connected` action for
   every listed device and never removes it; ids are per object-path lifetime (bluez.vala:296-298), so before the PR
   every scan device that appeared left a permanent exported action that unity-panel-service caches. Changes 1-2 stop
   the RSSI rebuilds; change 3 stops this growth. The leak remains for listed devices (pair/unpair cycles) and across
   a BlueZ restart (next_device_id is not reset): a follow-up, not this PR.
3. **Change 1 is complete:** update_device reads exactly Class, Alias, Name, Address, Icon, Connected, Paired, Trusted
   and UUIDs, all in is_menu_property. Blocked, ServicesResolved, Appearance, RSSI, TxPower, ManufacturerData and
   ServiceData are read nowhere in src/. The generated C frees key and val on every iteration and on the early return.
4. **same_as is complete** for what the menu shows.
5. **Change 2 is safe:** the only devices_changed subscriber (desktop.vala:72) rebuilds from the filtered get_devices();
   a connected device is always listed, so the connected state is derived as before. A device paired while known
   appears (Paired is relevant; it becomes listed).
6. **Change 4 is correct and fixes an old bug:** the table's reference is dropped; the handler closure holds self and a
   copy of the path, not the proxy; there is no use-after-free or re-entry. A re-added device gets a fresh proxy (the
   old code reused a stale cache). Removal now calls update_connected: before, removing the last connected device left
   the root icon on bluetooth-paired.
7. **No new races** with InterfacesAdded/Removed or a BlueZ restart.
8. **Non-blocking, small regression:** an unpaired, untrusted device that is connected (some BLE sensors, HID without
   bonding) disappears from the menu when it disconnects. BlueZ removed such temporary devices after TemporaryTimeout
   (30 s) anyway; GNOME hides them entirely.
9. **Non-blocking, existing before the PR:** after a failed connect_() the Connection switch stays on
   (desktop.vala:108-112, bluez.vala:471-494); scan-time rebuilds used to reset it by accident. connect_() is also a
   synchronous call on the main loop.
10. **Change 3: keep it, as he wrote it.** A user loses the Connection switch on a scan result (needs pairing, and the
    indicator has no agent) and "Send files..." to an unpaired phone. It matches LP #1557331 and #1325766, the
    12.04/14.04 indicator, GNOME, KDE, blueman, and BlueZ's own notion of a temporary device; with finding 2 it is not
    only cosmetic. Splitting it out would rewrite his commit for no gain.
11. **The mock is faithful enough.** Real BlueZ batches several properties in one signal, sends invalidated RSSI and
    TxPower when discovery stops, reports RSSI only on 8 dBm changes while ManufacturerData churns per advertisement,
    rotates addresses faster, and gives LE devices no Class or Icon. Conditions 2-3 cover these shapes.
12. **Not a crash-repro client:** the mock stands in for the service with well-formed BlueZ signals at realistic rates;
    the effect measured is growth, not a crash. Acceptable on the disposable target2, under condition 5.
13. **Changelog:** his two commits stay unchanged; our own follow-up commit changes only debian/changelog. (LP: #1557331)
    is attached to the memory sentence, but that bug is about the listing.

## Conditions

1. Fix rss() before any run counts; record free memory too.
2. Before/after, published +unity1 vs the PR build, same mock and parameters. Record each time:
   - org.gtk.Menus.Changed and org.gtk.Actions.Changed;
   - the action count (org.gtk.Actions.List on /com/canonical/indicator/bluetooth);
   - the indicator's system-bus match rules (Debug.Stats GetConnectionStats MatchRules) for change 4;
   - the PropertiesChanged actually sent (dbus-monitor on the system bus) and the add/remove pairs;
   - RSS of both processes.
3. Churn includes mixed batches (RSSI with ManufacturerData; Name with Alias at the same value) and an invalidated-only
   PropertiesChanged(RSSI) via EmitSignal. Expected with the PR: 0 Menus.Changed and 0 Actions.Changed.
4. `bt.sh listed` checks the menu labels and the root action state after each step: Alias rename (new label); RSSI on a
   listed device (no Changed); Alias set to its current value (no Changed); Paired=true on a scan device (it
   appears); UUIDs gaining OPP ("Send files..." appears); Connected toggle on the connected-only device (it disappears
   and reappears, root icon bluetooth-paired -> active -> paired); RemoveDevice of the connected device (root icon
   leaves bluetooth-paired); mock stop and restart (menu empties, then repopulates with listed devices only).
5. Bound the old-build churn: abort above a set unity-panel-service RSS or below a set free memory; cold-cycle target2
   afterwards.
6. One follow-up commit of ours on debian/changelog only: trailer "Ubuntu Unity Life Support
   <mihail.rozshko@gmail.com>" with our upload time from `date -u -R`; a "[ Aleksandr Gusarov ]" header above his
   bullet; optionally split the bullet so the user-visible listing change is its own line carrying (LP: #1557331).
7. On the board, outside this PR: stale per-device actions never pruned (finding 2); the switch not resynced after a
   failed connect and the synchronous connect_() (finding 9).
