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
status: review started; reproduction, existing-fix check and Design Challenger pending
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

Replies to the contributor go through May; findings for him are collected under "Facts for the contributor".
