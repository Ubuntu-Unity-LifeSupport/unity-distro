# indicator-bluetooth: external PR #1, BlueZ property churn and scan-only devices (UNITY-20261212-008)

Owner: agent B (target2). Assigned by C on 2026-12-12 on May's GO: review the external pull request
Ubuntu-Unity-LifeSupport/indicator-bluetooth#1 and, if it holds, publish it as 0.0.6+17.10.20170605-0ubuntu7+unity2,
keeping the contributor's authorship.

```yaml
task: UNITY-20261212-008
title: indicator-bluetooth - review and publish external PR #1 (ignore BlueZ advertisement property churn, list only
  paired/trusted/connected devices)
package: indicator-bluetooth 0.0.6+17.10.20170605-0ubuntu7+unity1 (live)
target_series: resolute
status: reproduced with a mock BlueZ (logs/02-04); existing fix NOT_FIXED (upstream-sweep.md); Design Challenger APPROVE (dc-round1.md); +unity2 built and tested (logs/05-09); Verifier PASS (verifier.md)
```

## The pull request

- Author: Aleksandr Gusarov (sanchox) <alexandergusarov@gmail.com>, opened 2026-11-07. Commits are co-authored with
  Claude.
- Base: our unity/resolute a373dcf, the published +unity1 (systemd-dev build-depend). The PR is directly on top of it.
- Commits:
  - e36f07bc5e157860749d73626151e985c7a12607 "bluez: ignore advertisement property churn, hide scan-only devices":
    src/bluez.vala (+102/-14), src/device.vala (+20/-1), src/bluetooth.vala (comment only).
  - 89585ede9d86cc5955a3bad134e8efc6f332591c "d/changelog: 0.0.6+17.10.20170605-0ubuntu7+unity2". Its trailer is
    "Aleksandr Gusarov <alexandergusarov@gmail.com>  Sat, 07 Nov 2026 16:32:46 +0100": not UTC.
- Source format 1.0, with no debian/patches. Ubuntu's own changes to this package are direct edits of src/, so the PR's
  form fits the package.
- The same change is open for Ayatana: AyatanaIndicators/ayatana-indicator-bluetooth#62.

What it changes, in src/bluez.vala:
1. The Device1 PropertiesChanged handler calls `update_device()` only when a property that the menu uses changes or is
   invalidated: Address, Alias, Class, Connected, Icon, Name, Paired, Trusted, UUIDs. RSSI, TxPower, ManufacturerData
   and ServiceData no longer rebuild the menu.
2. `update_device()` builds the new Device, compares it with the stored one (`Device.same_as`) and returns early when
   nothing changed. It emits `devices_changed` and `update_connected` only if the device is or was listed.
3. `get_devices()` lists only devices that are paired, trusted or connected (`is_listed`). Unpaired devices found by a
   scan are no longer in the menu (LP: #1557331). **User-visible.**
4. `device_removed()` also drops the device proxy from `path_to_device_proxy`, and emits `devices_changed` only if the
   removed device was listed.

The contributor's claims, not yet checked by us:
- On 24.04 with BlueZ 5.72 and about 60 BLE devices, unity-panel-service grew from 588 to 1346 MiB in 60 s.
- On 26.04 the same churn occurs during an active scan.
- With the change: 0 org.gtk.Menus.Changed during a 45 s scan.

## Plan

1. **Existing fix and expectations:** LP #1557331, Ayatana #62, newer Ubuntu/Debian/upstream, and what other desktops
   list. A bounded subagent sweep (upstream-sweep.md).
2. **Reproduction on target2.** The VM has no Bluetooth adapter (no /sys/class/bluetooth, bluetooth.service
   inactive). The plan is a mock BlueZ on the system bus (python3-dbusmock 0.38.1, bluez5 template) in place of
   bluetoothd, if the Design Challenger agrees. On the published +unity1, it would emit Device1 PropertiesChanged for
   RSSI and add or remove unpaired devices. Measured: org.gtk.Menus.Changed on the session bus, and the RSS of
   indicator-bluetooth-service and unity-panel-service.
3. **Design Challenger** on the PR as the design, including change 3 weighed against LP #1557331 and user expectations,
   and the mock-BlueZ method.
4. After APPROVE: his commits on a task branch with his authorship; the changelog trailer only if needed (UTC); build;
   the same measurements on the fixed build; checks that paired, trusted and connected devices still appear and
   update; Verifier; gate; publication.

## Results (2026-12-12, target2)

Setup (logs/01): Clean-2 plus the live archive (cinnamon-session +unity11, unity +unity17, the published
indicator-bluetooth +unity1) and python3-dbusmock 0.38.1. Each version ran in its own cold boot after the session manager
was at least 62 s old; the age is recorded only for +unity2 (64 s, logs/06). A mock BlueZ (`bt.sh mock`) owned org.bluez with adapter hci0, 60 unpaired scan devices, and three
listed devices: paired, trusted-only and connected-only (`bt.sh devices 60`).

**Reproduction on the published +unity1** (logs/02-04):
- The menu lists all 60 scan devices next to the three real ones (LP #1557331 reproduced). There are 72 exported
  actions and 131 system-bus match rules.
- `bt.sh churn` ran 120 s of scan churn (`churn.py`): RSSI alone, RSSI with ManufacturerData, Name and Alias set to
  their current value, and invalidated-only RSSI. It made 3600 Device1 PropertiesChanged, as counted on the system bus,
  and added and removed a device every 5 s.

| | +unity1 (published) | +unity2 (this build) |
|---|---|---|
| PropertiesChanged sent by the mock | 3600 | 3450 |
| InterfacesAdded / InterfacesRemoved | 23 / 22 | 21 / 20 |
| org.gtk.Menus.Changed from the indicator | **63 466** | **0** |
| org.gtk.Actions.Changed from the indicator | 23 | **0** |
| exported actions, before → after | 72 → 95 | 12 → 12 |
| system-bus match rules, before → after | 131 → 177 | 131 → 133 |
| indicator-bluetooth-service RSS | 9 660 → 12 452 kB | 8 880 → 8 904 kB |
| unity-panel-service RSS | 42 568 → 44 928 kB | 41 480 → 41 480 kB |

- **On +unity1:**
  - every PropertiesChanged rebuilt the menu: about 18 Menus.Changed per update, and 64-66 per single property change
    in logs/04;
  - every scan device that appeared left an exported action, and its proxy's two match rules stayed after it was
    removed.
- **On +unity2:**
  - nothing reached the session bus;
  - the actions stayed at 12;
  - the match rules rose by 2, one device's worth (21 added, 20 removed).
- **Not reproduced:** the contributor's gigabyte growth of unity-panel-service. Here it grew 2.4 MB in 120 s on +unity1.
  The signal flood and the leaks do reproduce. Real BLE scans differ from the mock (dc-round1.md finding 11), and the
  panel's growth may need the menu to be open.

**Listed devices on +unity2** (`bt.sh listed`, logs/09; the +unity1 baseline is logs/04; logs/08 is an earlier separate
run on +unity2 whose menu reader missed submenus):

| step | +unity2 |
|---|---|
| 1 Alias rename of the paired device | the new label, 4 Changed |
| 2 RSSI on the paired device | 0 Changed |
| 3 Alias set to its current value | 0 Changed |
| 4 PairDevice of a scan device | it appears, with "Send files..." (OPP) |
| 5 UUIDs of the trusted speaker gain OPP | its "Send files..." appears |
| 6a/6b the connected-only mouse disconnects / connects | it disappears / reappears; root icon bluetooth-paired → bluetooth-active → bluetooth-paired |
| 7 RemoveDevice of the connected mouse | the root icon leaves bluetooth-paired (+unity1 stayed on bluetooth-paired: DC finding 6) |
| 8a/8b mock stopped / restarted with 4 scan devices and the paired headset | the menu empties, then lists only the paired headset (+unity1 listed the scan devices again) |

**User-visible changes** (accepted by C on 2026-12-12 with the Design Challenger's reasoning):
- **Unpaired scan results are no longer listed.** Their Connection switch and "Send files..." are gone from the menu.
  The indicator has no pairing agent, and GNOME and KDE behave the same way.
- **Small regression:** a device that is connected but neither paired nor trusted (some BLE sensors, HID connected
  without bonding) disappears from the menu when it disconnects, so it cannot be reconnected from the indicator. BlueZ
  removes such temporary devices after 30 s anyway, and GNOME hides them entirely.

**Build note.** Ubuntu's 0ubuntu7 is source format 1.0 non-native: orig.tar.gz plus diff.gz. Built from the git tree
alone, the source came out native, and lintian flagged the version for a native package. That first, native build was
discarded and not tested.

The build used here (build/) has Ubuntu's orig tarball placed beside the source tree:
- downloaded 2026-12-12 over HTTPS from
  https://launchpad.net/ubuntu/+archive/primary/+sourcefiles/indicator-bluetooth/0.0.6+17.10.20170605-0ubuntu7/indicator-bluetooth_0.0.6+17.10.20170605.orig.tar.gz
- sha256 d67cf0687526c9e9e70c451242fd6f3db0588ce052d2ef498680fcea0083e846, equal to the Checksums-Sha256 entry of
  Ubuntu's indicator-bluetooth_0.0.6+17.10.20170605-0ubuntu7.dsc, fetched from the same Launchpad directory;
- the same sha256 appears in build/indicator-bluetooth_0.0.6+17.10.20170605-0ubuntu7+unity2.dsc.

**First source upload.** +unity2 is our first source upload of indicator-bluetooth. The published +unity1 was a binary-only
upload; only its .deb is in our pool.

Residual items, on the board:
- UNITY-20261212-010: per-device actions are never removed and ids are not reused (pair/unpair cycles, BlueZ restarts).
- UNITY-20261212-011: the Connection switch stays on after a failed connect_(); connect_() is synchronous. +unity2
  makes it more visible: on +unity1 the menu rebuilds during a scan reset a stuck switch by accident.

Script revisions: logs/02 (its first counts block), logs/03 and logs/04 were made with bt.sh as committed in 32fb56d.
That version picked the "32" of "uint32" as a process id, read match rules with a regex that never matched, and read
menu groups 0-12 only. The fixed lines are visible in logs/02 (the second and third counts blocks). logs/05-09 use
the committed bt.sh (6ee207d and later).
